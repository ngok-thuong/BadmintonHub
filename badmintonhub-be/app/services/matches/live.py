"""Live scoring ingest (UC-06-02, BR-06-13…16, I-09; ``MatchService.ingest_events`` of M7).

A batch is processed under ``SELECT … FOR UPDATE`` on the match row, so two devices (or two
retries) never interleave. For every event, in ``seq`` order:

- same ``client_event_id`` already stored → duplicate, the old ack is returned (I-09);
- ``seq ≤ last_seq`` with another ``client_event_id`` → ``SEQ_CONFLICT``;
- ``seq > last_seq + 1`` → ``SEQ_GAP`` (and every later event of the batch too);
- otherwise the server engine (replayed from the stored log) applies it; a rule violation or a
  client state that differs from the replay is rejected and stops the batch.

Accepted events are stored with the state after them, plus the derived ``game_end`` /
``switch_ends`` / ``match_end`` rows; ``match_games`` and the match status follow the engine
(an undo of the match point re-opens the match). A batch where nothing was accepted and
something was rejected answers with the first rejection as the HTTP error (``details`` carries
the server snapshot); a partly accepted batch answers 200 with the ``rejected`` list.
"""

import uuid
from datetime import timedelta

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import Match, MatchConfirmation, MatchGame, ScoreEvent
from app.schemas.match import EventsAckOut, RejectedEventOut, ScoreEventIn
from app.services.matches import common
from app.services.matches.common import http_status, is_score_admin, not_scorer, scorer_conflict
from app.services.matches.scoring import EventIn, Outcome, ScoringEngine, ScoringError
from app.services.matches.service import CONFIRM_WINDOW, publish_finished
from app.services.rbac.permissions import PermissionService

CLOCK_SKEW = timedelta(minutes=2)  # BR-06-16

_MESSAGES = {
    "SEQ_GAP": "Thiếu sự kiện ở giữa, hãy gửi lại từ last_seq + 1.",
    "SEQ_CONFLICT": "seq này đã được dùng cho một sự kiện khác.",
    "SCORE_STATE_MISMATCH": "Tỉ số trên máy khác với server, hãy tải lại trạng thái.",
    "ALREADY_CONFIRMED": "Đã có đội xác nhận kết quả, không hoàn tác được nữa.",
}


def _mismatch(e: ScoreEventIn, o: Outcome) -> bool:
    return (
        (e.score_a_after is not None and e.score_a_after != o.score_a)
        or (e.score_b_after is not None and e.score_b_after != o.score_b)
        or (e.server_team is not None and e.server_team != o.server_team)
        or (e.server_side is not None and e.server_side != o.server_side)
    )


class LiveScoringService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def _check_lock(self, m: Match, user_id: uuid.UUID, device_id: uuid.UUID | None) -> None:
        # ◐ match.score: the scorer must still be an active member of the club.
        ctx = (await PermissionService(self.db).context(m.club_id, user_id)).require("match.score")
        if m.scorer_id != user_id:
            # An admin could score, but the lock is elsewhere (EC "hai thiết bị cùng ghi").
            raise scorer_conflict() if is_score_admin(ctx) else not_scorer()
        if m.scorer_device_id is not None and device_id != m.scorer_device_id:
            raise scorer_conflict()

    async def ingest(
        self,
        match_id: uuid.UUID,
        user_id: uuid.UUID,
        device_id: uuid.UUID | None,
        events: list[ScoreEventIn],
    ) -> EventsAckOut:
        m = await common.load(self.db, match_id, lock=True)
        await self._check_lock(m, user_id, device_id)
        if m.status == "scheduled":
            raise AppError(409, "MATCH_NOT_STARTED", "Trận chưa bắt đầu.", {"status": m.status})
        if m.status not in ("live", "paused", "finished"):
            raise AppError(
                409, "MATCH_FINISHED", "Trận đã kết thúc hoặc đã huỷ.", {"status": m.status}
            )
        if m.scorer_device_id is None and device_id is not None:
            m.scorer_device_id = device_id  # first batch of a newly assigned scorer claims it

        stored = await common.client_events(self.db, m.id)
        by_cid = {e.client_event_id: e.seq for e in stored}
        engine = ScoringEngine.replay(common.rules_of(m), [common.to_input(e) for e in stored])
        confirmed = (
            await self.db.scalar(
                select(MatchConfirmation.team).where(MatchConfirmation.match_id == m.id).limit(1)
            )
            is not None
        )
        now = utcnow()
        lo = m.started_at or now
        last = m.last_seq
        accepted: list[int] = []
        duplicates: list[int] = []
        rejected: list[RejectedEventOut] = []
        stopped: str | None = None

        def reject(seq: int, code: str, message: str | None = None) -> None:
            rejected.append(
                RejectedEventOut(seq=seq, code=code, message=message or _MESSAGES.get(code, code))
            )

        for e in sorted(events, key=lambda x: x.seq):
            if e.client_event_id in by_cid:
                duplicates.append(by_cid[e.client_event_id])
                continue
            if stopped is not None:
                reject(e.seq, "SEQ_GAP")
                continue
            if e.seq <= last:
                reject(e.seq, "SEQ_CONFLICT")
                continue
            if e.seq > last + 1:
                reject(e.seq, "SEQ_GAP")
                stopped = "SEQ_GAP"
                continue
            if engine.state.finished and e.kind == "undo" and confirmed:
                reject(e.seq, "ALREADY_CONFIRMED")  # BR-06-09
                stopped = "ALREADY_CONFIRMED"
                continue
            snap = engine.snapshot()
            try:
                o = engine.apply(EventIn(e.seq, e.kind, e.team, e.reverts_seq))
            except ScoringError as x:
                reject(e.seq, x.code, x.message)
                stopped = x.code
                continue
            if _mismatch(e, o):
                engine.restore(snap)
                reject(e.seq, "SCORE_STATE_MISMATCH")
                stopped = "SCORE_STATE_MISMATCH"
                continue
            at = e.occurred_at or now
            at = min(max(at, lo), now + CLOCK_SKEW)
            self.db.add(
                ScoreEvent(
                    match_id=m.id,
                    seq=e.seq,
                    game_no=o.game_no,
                    kind=e.kind,
                    team=e.team if e.kind in ("point", "serve_change") else None,
                    score_a_after=o.score_a,
                    score_b_after=o.score_b,
                    server_team=o.server_team,
                    server_side=o.server_side,
                    client_event_id=e.client_event_id,
                    occurred_at=at,
                    recorded_by=user_id,
                    reverts_seq=o.reverts_seq,
                    received_at=now,
                    device_id=device_id,
                )
            )
            for kind in o.derived:
                self.db.add(
                    ScoreEvent(
                        match_id=m.id,
                        seq=e.seq,
                        game_no=o.game_no,
                        kind=kind,
                        team=o.game.winner if o.game and kind != "switch_ends" else None,
                        score_a_after=o.score_a,
                        score_b_after=o.score_b,
                        server_team=o.server_team,
                        server_side=o.server_side,
                        occurred_at=at,
                        recorded_by=user_id,
                        received_at=now,
                        device_id=device_id,
                    )
                )
            by_cid[e.client_event_id] = e.seq
            last = e.seq
            accepted.append(e.seq)

        state = common.state_out(engine)
        if not accepted and rejected:
            first = rejected[0]
            raise AppError(
                http_status(first.code),
                first.code,
                first.message,
                {
                    "last_seq": last,
                    "rejected": [r.model_dump() for r in rejected],
                    "duplicates": duplicates,
                    "state": state.model_dump(),
                },
            )
        if accepted:
            await self.db.flush()
            await self._sync(m, engine, last)
        await self.db.flush()
        return EventsAckOut(
            accepted=accepted,
            duplicates=duplicates,
            rejected=rejected,
            last_seq=last,
            status=m.status,
            state=state,
        )

    async def _sync(self, m: Match, engine: ScoringEngine, last: int) -> None:
        """match_games, status, winner and the outbox events follow the engine."""
        s = engine.state
        m.last_seq = last
        games = {g.game_no: g for g in await common.games(self.db, m.id)}
        await self.db.execute(
            delete(MatchGame).where(MatchGame.match_id == m.id, MatchGame.game_no > len(s.games))
        )
        for g in s.games:
            row = games.get(g.no)
            if row is None:
                self.db.add(
                    MatchGame(
                        match_id=m.id, game_no=g.no, score_a=g.a, score_b=g.b, winner_team=g.winner
                    )
                )
            elif (row.score_a, row.score_b) != (g.a, g.b):
                row.score_a, row.score_b, row.winner_team = g.a, g.b, g.winner
        before = m.status
        now = utcnow()
        if s.finished:
            if m.status != "finished":
                m.status, m.winner_team, m.ended_at = "finished", s.winner, now
                m.end_reason = "completed"
                m.confirm_deadline_at = now + CONFIRM_WINDOW
        else:
            if m.status == "finished":  # BR-06-09: undo of the match point
                m.winner_team = m.ended_at = m.end_reason = m.confirm_deadline_at = None
            m.status = "paused" if s.paused else "live"
        await self.db.flush()
        publish(
            self.db,
            "match.score_updated",
            "match",
            m.id,
            {
                "seq": last,
                "game_no": s.game_no,
                "score_a": s.score_a,
                "score_b": s.score_b,
                "server_team": s.server,
                "server_side": s.server_side,
                "games": [{"no": g.no, "a": g.a, "b": g.b, "w": g.winner} for g in s.games],
                "status": m.status,
                "interval_seconds": s.break_seconds or None,
            },
        )
        if m.status != before:
            publish(
                self.db, "match.status_changed", "match", m.id, {"from": before, "to": m.status}
            )
            if m.status == "finished":
                publish_finished(self.db, m, [(g.a, g.b) for g in s.games])
