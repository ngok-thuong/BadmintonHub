"""MatchService / PairingService (F06 UC-06-01, 02 A1/A5/A7, 05 A1, 09; module M7).

Line-ups only use people ``checked_in`` to the session (BR-06-01, F05 BR-05-19) and not in a
``live`` / ``paused`` match; one live match per court (BR-06-03). Scoring itself lives in
``live.py``; confirmations / disputes in ``confirmations.py``.
"""

import uuid
from datetime import datetime, timedelta
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.models import (
    ClubMember,
    Match,
    MatchGame,
    MatchParticipant,
    ScoreEvent,
    Session,
    SessionRegistration,
    User,
)
from app.schemas.match import (
    BenchPlayerOut,
    EloPreviewOut,
    MatchCreate,
    MatchOut,
    MatchResultCreate,
    RatingPreviewIn,
    ScoreEventOut,
    SuggestIn,
    SuggestOut,
    _Lineup,
)
from app.services.matches import common
from app.services.matches.common import (
    OPEN_FOR_SCORING,
    PLAYING,
    is_score_admin,
    match_not_found,
    not_scorer,
)
from app.services.matches.confirm_qr import make_token
from app.services.matches.pairing import Candidate, PairingError, fits, lineup_fits, suggest
from app.services.matches.scoring import (
    InvalidMatchScore,
    Rules,
    default_cap,
    validate_result,
)
from app.services.rating.elo import K_FACTOR, preview
from app.services.rating.service import EloService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService, permission_denied
from app.services.rbac.step_up import StepUpService
from app.services.sessions import slots
from app.services.sessions.service import club_id_of, eff_status, session_not_found

CREATE_BEFORE_START = timedelta(minutes=30)  # UC-06-01 precondition
RESULT_WINDOW = timedelta(days=7)  # BR-06-30
CONFIRM_WINDOW = timedelta(hours=24)  # BR-06-19
VOID_WINDOW = timedelta(days=7)  # UC-06-05 A1
QR_TTL = timedelta(minutes=5)  # UC-06-04 E3


class MatchService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    # ------------------------------------------------------------------ access
    async def session(self, session_id: uuid.UUID, *, lock: bool = False) -> Session:
        s = await (
            slots.lock_session(self.db, session_id) if lock else self.db.get(Session, session_id)
        )
        if s is None:
            raise session_not_found()
        return s

    async def session_ctx(
        self, session_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> tuple[Session, MemberContext]:
        s = await self.session(session_id, lock=lock)
        return s, await self.perms.context(club_id_of(s), user_id)

    async def context(self, m: Match, user_id: uuid.UUID) -> MemberContext:
        return await self.perms.context(m.club_id, user_id)

    async def viewable(self, match_id: uuid.UUID, user_id: uuid.UUID) -> Match:
        """F06 §7: club members (and the players of the match) see a match."""
        m = await common.load(self.db, match_id)
        ctx = await self.context(m, user_id)
        if ctx.is_member:
            return m
        if await self.db.get(MatchParticipant, (m.id, user_id)) is not None:
            return m
        raise match_not_found()

    async def detail(self, match_id: uuid.UUID, user_id: uuid.UUID) -> MatchOut:
        return await common.match_out(self.db, await self.viewable(match_id, user_id))

    async def list_session(self, session_id: uuid.UUID, user_id: uuid.UUID) -> list[MatchOut]:
        s, ctx = await self.session_ctx(session_id, user_id)
        if not ctx.is_member:
            raise AppError(403, "NOT_A_MEMBER", "Bạn chưa là thành viên CLB này.")
        rows = (
            await self.db.scalars(
                select(Match).where(Match.session_id == s.id).order_by(Match.created_at)
            )
        ).all()
        return [await common.match_out(self.db, m) for m in rows]

    async def events(
        self, match_id: uuid.UUID, user_id: uuid.UUID, after_seq: int, limit: int
    ) -> list[ScoreEventOut]:
        m = await self.viewable(match_id, user_id)
        rows = (
            await self.db.scalars(
                select(ScoreEvent)
                .where(ScoreEvent.match_id == m.id, ScoreEvent.seq > after_seq)
                .order_by(ScoreEvent.seq, ScoreEvent.id)
                .limit(limit)
            )
        ).all()
        return [
            ScoreEventOut(
                seq=e.seq,
                game_no=e.game_no,
                kind=e.kind,
                team=e.team,
                score_a_after=e.score_a_after,
                score_b_after=e.score_b_after,
                server_team=e.server_team,
                server_side=e.server_side,
                client_event_id=e.client_event_id,
                reverts_seq=e.reverts_seq,
                occurred_at=e.occurred_at,
                received_at=e.received_at,
            )
            for e in rows
        ]

    # ------------------------------------------------------------------ bench
    async def _started_matches(self, session_id: uuid.UUID) -> list[uuid.UUID]:
        return list(
            (
                await self.db.scalars(
                    select(Match.id)
                    .where(
                        Match.session_id == session_id,
                        Match.started_at.is_not(None),
                        Match.status != "void",
                    )
                    .order_by(Match.started_at, Match.id)
                )
            ).all()
        )

    async def _busy(
        self, user_ids: list[uuid.UUID], exclude: uuid.UUID | None = None
    ) -> set[uuid.UUID]:
        if not user_ids:
            return set()
        q = (
            select(MatchParticipant.user_id)
            .join(Match, Match.id == MatchParticipant.match_id)
            .where(MatchParticipant.user_id.in_(user_ids), Match.status.in_(PLAYING))
        )
        if exclude is not None:
            q = q.where(Match.id != exclude)
        return set((await self.db.scalars(q)).all())

    async def _checked_in(self, session_id: uuid.UUID) -> list[uuid.UUID]:
        return [
            u
            for u in (
                await self.db.scalars(
                    select(SessionRegistration.user_id)
                    .where(
                        SessionRegistration.session_id == session_id,
                        SessionRegistration.status == "checked_in",
                        SessionRegistration.user_id.is_not(None),
                    )
                    .order_by(SessionRegistration.checked_in_at, SessionRegistration.id)
                )
            ).all()
            if u is not None
        ]

    async def _waited(
        self, session_id: uuid.UUID, user_ids: list[uuid.UUID]
    ) -> dict[uuid.UUID, int]:
        """§3.1 step 1: matches started in the session since the player's last one; someone
        who has not played yet waited for all of them."""
        started = await self._started_matches(session_id)
        last: dict[uuid.UUID, int] = {}
        if started:
            idx = {mid: i for i, mid in enumerate(started)}
            for mid, uid in (
                await self.db.execute(
                    select(MatchParticipant.match_id, MatchParticipant.user_id).where(
                        MatchParticipant.match_id.in_(started)
                    )
                )
            ).all():
                last[uid] = max(last.get(uid, -1), idx[mid])
        n = len(started)
        return {u: (n - 1 - last[u]) if u in last else n for u in user_ids}

    async def _bench(self, s: Session, event_type: str | None) -> list[BenchPlayerOut]:
        ids = await self._checked_in(s.id)
        busy = await self._busy(ids)
        free = [u for u in ids if u not in busy]
        profiles = await common.profiles_of(self.db, free)
        rows = await common.ratings_rows(self.db, free)
        ratings = await common.current_ratings(self.db, free)
        waited = await self._waited(s.id, free)
        out = []
        for u in free:
            p = profiles.get(u)
            g = p.gender if p else None
            out.append(
                BenchPlayerOut(
                    user_id=u,
                    display_name=common.display_name(p),
                    avatar_key=p.avatar_key if p else None,
                    gender=g,
                    rating=ratings[u],
                    provisional=(rows[u].provisional_left > 0) if u in rows else True,
                    waited_turns=waited[u],
                    fits=fits(event_type, g) if event_type else None,
                )
            )
        return out

    async def bench(
        self, session_id: uuid.UUID, user_id: uuid.UUID, event_type: str | None
    ) -> list[BenchPlayerOut]:
        s, ctx = await self.session_ctx(session_id, user_id)
        ctx.require("match.create")
        return await self._bench(s, event_type)

    async def suggest(
        self, session_id: uuid.UUID, user_id: uuid.UUID, body: SuggestIn
    ) -> SuggestOut:
        s, ctx = await self.session_ctx(session_id, user_id)
        ctx.require("match.create")
        bench = await self._bench(s, body.event_type)
        free = {b.user_id for b in bench}
        if body.locked:
            await self._check_present(s, [u for u in body.locked if u not in free])
        seed = body.seed if body.seed is not None else len(await self._started_matches(s.id))
        by_id = {str(b.user_id): b for b in bench}
        try:
            p = suggest(
                body.event_type,
                [
                    Candidate(str(b.user_id), b.rating or 1200, b.gender, b.waited_turns)
                    for b in bench
                ],
                locked=[str(u) for u in body.locked],
                seed=seed,
                keep_on_a=str(user_id),
                mode=body.mode,
            )
        except PairingError as e:
            raise AppError(422, e.code, e.message, e.details) from None
        team_a = [by_id[c.id] for c in p.team_a]
        team_b = [by_id[c.id] for c in p.team_b]
        pv = preview([c.rating for c in p.team_a], [c.rating for c in p.team_b])
        return SuggestOut(
            event_type=body.event_type,
            mode=body.mode,
            seed=seed,
            team_a=team_a,
            team_b=team_b,
            preview=common.preview_out(pv),
        )

    async def preview(self, body: RatingPreviewIn) -> EloPreviewOut:
        ids = [*body.team_a, *body.team_b]
        now = await common.current_ratings(self.db, ids)
        return common.preview_out(
            preview([now[u] for u in body.team_a], [now[u] for u in body.team_b], body.k_factor)
        )

    # ------------------------------------------------------------------ line-up checks
    async def _check_present(self, s: Session, user_ids: list[uuid.UUID]) -> None:
        if not user_ids:
            return
        present = set(await self._checked_in(s.id))
        missing = [u for u in user_ids if u not in present]
        if missing:  # E1
            raise AppError(
                409,
                "PLAYER_NOT_CHECKED_IN",
                "Người chơi chưa check-in buổi này.",
                {"user_ids": [str(u) for u in missing]},
            )
        busy = await self._busy(user_ids)
        if busy:  # E2
            raise AppError(
                409,
                "PLAYER_BUSY",
                "Người chơi đang ở một trận khác.",
                {"user_ids": [str(u) for u in busy]},
            )

    async def _lineup(self, s: Session, body: _Lineup, ranked: bool, *, busy: bool) -> None:
        ids = [*body.team_a, *body.team_b]
        present = set(await self._checked_in(s.id))
        missing = [u for u in ids if u not in present]
        if missing:
            raise AppError(
                409,
                "PLAYER_NOT_CHECKED_IN",
                "Người chơi chưa check-in buổi này.",
                {"user_ids": [str(u) for u in missing]},
            )
        profiles = await common.profiles_of(self.db, ids)

        def g(u: uuid.UUID) -> str | None:
            p = profiles.get(u)
            return p.gender if p else None

        if not lineup_fits(
            body.event_type, [g(u) for u in body.team_a], [g(u) for u in body.team_b]
        ):
            wrong = [u for u in ids if not fits(body.event_type, g(u))]
            raise AppError(  # E3 / BR-06-02
                422,
                "EVENT_TYPE_MISMATCH",
                "Người chơi không phù hợp nội dung thi đấu.",
                {"event_type": body.event_type, "user_ids": [str(u) for u in wrong]},
            )
        if busy:
            taken = await self._busy(ids)
            if taken:
                raise AppError(
                    409,
                    "PLAYER_BUSY",
                    "Người chơi đang ở một trận khác.",
                    {"user_ids": [str(u) for u in taken]},
                )
        if ranked:  # E6 / BR-06-20
            club_id = club_id_of(s)
            club = await self.perms.club(club_id)
            bad = [
                u
                for u in ids
                if not (await self.perms.context(club_id, u, club=club)).can("match.ranked.play")
            ]
            if bad:
                raise AppError(
                    422,
                    "PLAYER_NOT_RANKED_ELIGIBLE",
                    "Có người chơi không được đánh trận xếp hạng. Hãy chuyển sang giao hữu.",
                    {"user_ids": [str(u) for u in bad]},
                )

    async def _court_busy(
        self, session_id: uuid.UUID, court: str | None, exclude: uuid.UUID | None = None
    ) -> None:
        if not court:
            return
        q = select(Match.id).where(
            Match.session_id == session_id, Match.court_label == court, Match.status.in_(PLAYING)
        )
        if exclude is not None:
            q = q.where(Match.id != exclude)
        if await self.db.scalar(q.limit(1)) is not None:  # E4 / BR-06-03
            raise AppError(
                409, "COURT_BUSY", f"{court} đang có trận diễn ra.", {"court_label": court}
            )

    @staticmethod
    def _rules(body: _Lineup) -> Rules:
        return Rules(
            best_of=body.best_of,
            points_to_win=body.points_to_win,
            point_cap=body.point_cap or default_cap(body.points_to_win),
        )

    async def _create_rows(
        self,
        s: Session,
        body: _Lineup,
        *,
        user_id: uuid.UUID,
        scorer_id: uuid.UUID,
        ranked: bool,
        status: str,
        rules: Rules,
    ) -> Match:
        ids = [*body.team_a, *body.team_b]
        now_ratings = await common.current_ratings(self.db, ids)
        pv = preview(
            [now_ratings[u] for u in body.team_a], [now_ratings[u] for u in body.team_b], K_FACTOR
        )
        m = Match(
            session_id=s.id,
            club_id=club_id_of(s),
            event_type=body.event_type,
            is_ranked=ranked,
            best_of=rules.best_of,
            points_to_win=rules.points_to_win,
            point_cap=rules.point_cap,
            court_label=body.court_label,
            scorer_id=scorer_id,
            status=status,
            k_factor=K_FACTOR,
            expected_a=Decimal(str(round(pv.expected_a, 4))),
            created_by=user_id,
            last_seq=0,
        )
        self.db.add(m)
        await self.db.flush()
        for team, members in (("A", body.team_a), ("B", body.team_b)):
            for pos, u in enumerate(members, start=1):
                self.db.add(
                    MatchParticipant(
                        match_id=m.id,
                        user_id=u,
                        team=team,
                        position=pos,
                        rating_before=now_ratings[u],
                    )
                )
        await self.db.flush()
        publish(
            self.db,
            "match.created",
            "match",
            m.id,
            {
                "session_id": str(s.id),
                "club_id": str(m.club_id),
                "court_label": m.court_label,
                "event_type": m.event_type,
                "is_ranked": ranked,
                "status": status,
                "user_ids": [str(u) for u in ids],
            },
        )
        return m

    # ------------------------------------------------------------------ create (UC-06-01)
    async def create(self, session_id: uuid.UUID, user_id: uuid.UUID, body: MatchCreate) -> Match:
        s, ctx = await self.session_ctx(session_id, user_id, lock=True)
        ctx.require("match.create")
        now = utcnow()
        eff = eff_status(s, await slots.holders(self.db, s.id), now)
        early = eff in ("open", "full", "closed") and now >= s.start_at - CREATE_BEFORE_START
        if eff != "ongoing" and not early:
            raise AppError(
                409,
                "SESSION_NOT_ONGOING",
                "Chỉ tạo trận khi buổi đang diễn ra (hoặc trong 30 phút trước giờ bắt đầu).",
                {"status": eff},
            )
        ranked = s.ranked_default if body.is_ranked is None else body.is_ranked
        await self._lineup(s, body, ranked, busy=True)
        if not body.queue:
            await self._court_busy(s.id, body.court_label)
        scorer_id = body.scorer_id or user_id
        if scorer_id != user_id:  # A1: a member who is present
            member = await self.db.scalar(
                select(ClubMember.id).where(
                    ClubMember.club_id == club_id_of(s),
                    ClubMember.user_id == scorer_id,
                    ClubMember.status == "active",
                )
            )
            if member is None and scorer_id not in set(await self._checked_in(s.id)):
                raise validation_error("scorer_id", "Người ghi điểm phải là thành viên có mặt.")
        return await self._create_rows(
            s,
            body,
            user_id=user_id,
            scorer_id=scorer_id,
            ranked=ranked,
            status="scheduled",
            rules=self._rules(body),
        )

    # ------------------------------------------------------------------ results (UC-06-09)
    async def enter_result(
        self, session_id: uuid.UUID, user_id: uuid.UUID, body: MatchResultCreate
    ) -> Match:
        s, ctx = await self.session_ctx(session_id, user_id, lock=True)
        ctx.require("match.score")
        if not is_score_admin(ctx):
            raise permission_denied("match.score", "Chỉ Ban chuyên môn được nhập kết quả trận.")
        now = utcnow()
        if now < s.start_at:
            raise AppError(409, "SESSION_NOT_ONGOING", "Buổi chưa diễn ra.", {"status": s.status})
        if now > s.end_at + RESULT_WINDOW:  # BR-06-30
            raise AppError(
                409,
                "RESULT_WINDOW_CLOSED",
                "Chỉ nhập kết quả trong vòng 7 ngày kể từ buổi.",
                {"session_end_at": s.end_at.isoformat()},
            )
        rules = self._rules(body)
        try:
            games = validate_result([(g.a, g.b) for g in body.games], rules)
        except InvalidMatchScore as e:
            msg = (
                "Tỉ số game không hợp lệ."
                if e.code == "INVALID_GAME_SCORE"
                else "Số game không hợp lệ: trận dừng khi một đội thắng đủ số game."
            )
            raise AppError(422, e.code, msg, {"game_no": e.game_no}) from None
        ranked = s.ranked_default if body.is_ranked is None else body.is_ranked
        await self._lineup(s, body, ranked, busy=False)
        m = await self._create_rows(
            s,
            body,
            user_id=user_id,
            scorer_id=user_id,
            ranked=ranked,
            status="finished",
            rules=rules,
        )
        ended = body.ended_at or now
        m.started_at = body.started_at or min(s.start_at, ended)
        m.ended_at = ended
        m.winner_team = games[-1].winner
        m.end_reason = "completed"
        m.confirm_deadline_at = now + CONFIRM_WINDOW
        for g in games:
            self.db.add(
                MatchGame(
                    match_id=m.id, game_no=g.no, score_a=g.a, score_b=g.b, winner_team=g.winner
                )
            )
        await self.db.flush()
        publish_finished(self.db, m, [(g.a, g.b) for g in games])
        return m

    # ------------------------------------------------------------------ start / scorer
    async def start(
        self, match_id: uuid.UUID, user_id: uuid.UUID, device_id: uuid.UUID | None
    ) -> Match:
        m0 = await common.load(self.db, match_id)
        if m0.session_id is not None:
            await slots.lock_session(self.db, m0.session_id)
        m = await common.load(self.db, match_id, lock=True)
        # ◐ match.score: being ``scorer_id`` counts only while the scorer is an active member.
        (await self.context(m, user_id)).require("match.score")
        if m.scorer_id != user_id:
            raise not_scorer()
        if m.status != "scheduled":
            raise AppError(
                409,
                "MATCH_NOT_SCHEDULED",
                "Trận đã bắt đầu hoặc đã kết thúc.",
                {"status": m.status},
            )
        if m.session_id is not None:
            await self._court_busy(m.session_id, m.court_label, exclude=m.id)
        ids = [p.user_id for p in await common.participants(self.db, m.id)]
        taken = await self._busy(ids, exclude=m.id)
        if taken:
            raise AppError(
                409,
                "PLAYER_BUSY",
                "Người chơi đang ở một trận khác.",
                {"user_ids": [str(u) for u in taken]},
            )
        m.status, m.started_at, m.scorer_device_id = "live", utcnow(), device_id
        try:
            await self.db.flush()
        except IntegrityError:  # uq_matches_session_court_live: lost a race on the court
            raise AppError(409, "COURT_BUSY", "Sân đang có trận diễn ra.") from None
        publish(self.db, "match.status_changed", "match", m.id, {"status": "live"})
        return m

    async def transfer_scorer(
        self,
        match_id: uuid.UUID,
        user_id: uuid.UUID,
        device_id: uuid.UUID | None,
        target: uuid.UUID | None,
    ) -> Match:
        """A7 / BR-06-14: the lock moves to the target (the caller's device when the caller
        takes it); the previous device gets SCORER_CONFLICT on its next batch."""
        m = await common.load(self.db, match_id, lock=True)
        ctx = (await self.context(m, user_id)).require("match.score")
        if m.scorer_id != user_id and not is_score_admin(ctx):
            raise not_scorer()
        if m.status not in OPEN_FOR_SCORING:
            raise AppError(409, "MATCH_FINISHED", "Trận đã kết thúc.", {"status": m.status})
        new = target or user_id
        if new != user_id:
            member = await self.db.scalar(
                select(ClubMember.id).where(
                    ClubMember.club_id == m.club_id,
                    ClubMember.user_id == new,
                    ClubMember.status == "active",
                )
            )
            if member is None:
                raise validation_error("user_id", "Người ghi điểm phải là thành viên CLB.")
        before = m.scorer_id
        m.scorer_id = new
        m.scorer_device_id = device_id if new == user_id else None
        await self.db.flush()
        publish(
            self.db,
            "match.scorer_changed",
            "match",
            m.id,
            {"from": str(before), "to": str(new)},
        )
        return m

    async def confirm_qr(self, match_id: uuid.UUID, user_id: uuid.UUID) -> tuple[str, datetime]:
        m = await common.load(self.db, match_id)
        ctx = (await self.context(m, user_id)).require("match.score")
        if m.scorer_id != user_id and not is_score_admin(ctx):
            raise not_scorer()
        if m.status != "finished":
            raise AppError(409, "MATCH_NOT_FINISHED", "Trận chưa kết thúc.", {"status": m.status})
        exp = utcnow() + QR_TTL
        return make_token(m.id, exp), exp

    # ------------------------------------------------------------------ void (A5, UC-06-05)
    async def void(
        self,
        match_id: uuid.UUID,
        user: User,
        reason: str,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> Match:
        m = await common.load(self.db, match_id, lock=True)
        ctx = await self.context(m, user.id)
        before = {"status": m.status}
        now = utcnow()
        reversed_ = 0
        if m.status in OPEN_FOR_SCORING:
            # UC-06-02 A5: "Huỷ trận (không tính Elo)" by the scorer or the BCM.
            ctx.require("match.score")  # a scorer who left the club is no longer one
            if m.scorer_id != user.id and not ctx.can("match.create"):
                raise not_scorer()
        elif m.status == "disputed":
            ctx.require("match.void")
        elif m.status == "confirmed":
            ctx.require("match.void")
            if m.confirmed_at is not None and now > m.confirmed_at + VOID_WINDOW:
                raise AppError(
                    409,
                    "VOID_WINDOW_CLOSED",
                    "Chỉ huỷ được trận đã xác nhận trong vòng 7 ngày.",
                    {"confirmed_at": m.confirmed_at.isoformat()},
                )
            ch = await step_up.consume(
                user, "match.void", step_up_token, {"match_id": str(m.id), "reason": reason}
            )
            actor.auth_method, actor.step_up_id = "otp", ch.id
            reversed_ = len(await EloService(self.db).reverse_match(m, user.id, reason))
        else:
            raise AppError(
                409,
                "MATCH_NOT_VOIDABLE",
                "Trận đã kết thúc đang chờ xác nhận: hãy khiếu nại để BCM xử lý.",
                {"status": m.status},
            )
        m.status = "void"
        m.end_reason = "cancelled"
        m.void_reason = reason
        m.ended_at = m.ended_at or now
        m.scorer_device_id = None
        await self.db.flush()
        await AuditService(self.db).record(
            m.club_id,
            actor,
            "match.void",
            "match",
            m.id,
            before,
            {"status": "void", "reason": reason, "rating_events_reversed": reversed_},
        )
        publish(
            self.db,
            "match.voided",
            "match",
            m.id,
            {"from": before["status"], "reason": reason, "elo_reversed": reversed_ > 0},
        )
        return m


def publish_finished(db: AsyncSession, m: Match, games: list[tuple[int, int]]) -> None:
    """``match.finished``: asks both teams to confirm (F06 §8 match_confirm_request)."""
    publish(
        db,
        "match.finished",
        "match",
        m.id,
        {
            "club_id": str(m.club_id),
            "winner_team": m.winner_team,
            "games": [{"a": a, "b": b} for a, b in games],
            "confirm_deadline_at": m.confirm_deadline_at.isoformat()
            if m.confirm_deadline_at
            else None,
        },
    )
