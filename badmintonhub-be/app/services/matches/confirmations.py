"""ConfirmationService (F06 UC-06-04, UC-06-05; BR-06-18/19/22).

Each team confirms once (I-14, PK ``(match_id, team)``) with the app of one of its own players
(``tap``) or by scanning the scorer's QR (``qr``). Both teams → ``confirmed`` and, for a ranked
match, the Elo is applied in the same transaction (idempotent, ``EloService``). A dispute moves
the match to ``disputed`` for the BCM; after 24 h a match one team confirmed and nobody
disputed is confirmed by ``match_auto_confirm``.
"""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.models import Match, MatchConfirmation, MatchGame, MatchParticipant, User
from app.schemas.match import ConfirmIn, ResolveIn
from app.services.matches import common
from app.services.matches.common import is_score_admin
from app.services.matches.confirm_qr import check_token
from app.services.matches.scoring import InvalidMatchScore, validate_result
from app.services.rating.service import EloService, RatingChange
from app.services.rbac.audit import SYSTEM, AuditActor, AuditService
from app.services.rbac.permissions import PermissionService, permission_denied

OVERDUE_NOTICE_WINDOW = timedelta(minutes=10)  # one notice per job period


class ConfirmationService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def confirm_match(self, m: Match, now: datetime) -> list[RatingChange]:
        m.status, m.confirmed_at = "confirmed", now
        m.scorer_device_id = None
        await self.db.flush()
        changes = await EloService(self.db).apply_match(m)
        publish(
            self.db,
            "match.confirmed",
            "match",
            m.id,
            {
                "club_id": str(m.club_id),
                "is_ranked": m.is_ranked,
                "winner_team": m.winner_team,
                "ratings": [
                    {"user_id": str(c.user_id), "before": c.before, "after": c.after}
                    for c in changes
                ],
            },
        )
        return changes

    async def submit(self, match_id: uuid.UUID, user: User, body: ConfirmIn) -> Match:
        m = await common.load(self.db, match_id, lock=True)
        p = await self.db.get(MatchParticipant, (m.id, user.id))
        if p is None or p.team != body.team:  # E1 / BR-06-18: nobody confirms for the other team
            raise AppError(
                403, "NOT_PARTICIPANT", "Bạn không thuộc đội này nên không thể xác nhận."
            )
        if await self.db.get(MatchConfirmation, (m.id, body.team)) is not None:  # E2 / I-14
            raise AppError(409, "ALREADY_CONFIRMED", f"Đội {body.team} đã xác nhận rồi.")
        if m.status != "finished":  # E4
            raise AppError(409, "MATCH_NOT_FINISHED", "Trận chưa kết thúc.", {"status": m.status})
        now = utcnow()
        if body.method == "qr" and not check_token(m.id, body.qr_token, now):  # E3
            raise AppError(422, "CONFIRM_QR_INVALID", "Mã xác nhận không đúng hoặc đã hết hạn.")
        if body.decision == "dispute":
            if m.confirm_deadline_at is not None and now > m.confirm_deadline_at:
                raise AppError(409, "DISPUTE_WINDOW_CLOSED", "Đã quá 24 giờ, không thể khiếu nại.")
            if not (body.note or "").strip():
                raise validation_error("note", "Cần ghi lý do khiếu nại.")
        self.db.add(
            MatchConfirmation(
                match_id=m.id,
                team=body.team,
                user_id=user.id,
                method=body.method,
                decision=body.decision,
                note=(body.note or "").strip() or None,
            )
        )
        await self.db.flush()
        if body.decision == "dispute":  # A1
            m.status = "disputed"
            m.scorer_device_id = None
            await self.db.flush()
            publish(
                self.db,
                "match.disputed",
                "match",
                m.id,
                {"club_id": str(m.club_id), "team": body.team, "by": str(user.id)},
            )
            return m
        rows = await common.confirmations(self.db, m.id)
        if {r.team for r in rows if r.decision == "confirm"} == {"A", "B"}:
            await self.confirm_match(m, now)
        else:
            publish(
                self.db,
                "match.confirmation",
                "match",
                m.id,
                {"team": body.team, "user_id": str(user.id), "waiting_for": other(body.team)},
            )
        return m

    async def resolve(
        self, match_id: uuid.UUID, user: User, body: ResolveIn, actor: AuditActor
    ) -> Match:
        """UC-06-05 step 3 (and UC-06-04 A2: nobody confirmed within 24 h, the BCM decides)."""
        m = await common.load(self.db, match_id, lock=True)
        ctx = await PermissionService(self.db).context(m.club_id, user.id)
        ctx.require("match.score")
        if not is_score_admin(ctx):
            raise permission_denied("match.score", "Chỉ Ban chuyên môn xử lý khiếu nại.")
        now = utcnow()
        rows = await common.confirmations(self.db, m.id)
        overdue = (
            m.status == "finished"
            and not rows
            and m.confirm_deadline_at is not None
            and now > m.confirm_deadline_at
        )
        if m.status != "disputed" and not overdue:
            raise AppError(
                409,
                "MATCH_NOT_DISPUTED",
                "Chỉ xử lý trận đang khiếu nại hoặc quá hạn xác nhận.",
                {"status": m.status},
            )
        if any(r.decision == "dispute" and r.user_id == user.id for r in rows):  # A2
            raise AppError(
                403,
                "SELF_RESOLVE_FORBIDDEN",
                "Bạn là người khiếu nại nên không thể tự xử lý. Cần BCM khác hoặc Chủ nhiệm.",
            )
        before = {
            "status": m.status,
            "winner_team": m.winner_team,
            "games": [(g.score_a, g.score_b) for g in await common.games(self.db, m.id)],
        }
        if body.action == "void":
            m.status, m.end_reason, m.void_reason = "void", "cancelled", body.note
            await self.db.flush()
            publish(self.db, "match.voided", "match", m.id, {"from": before["status"]})
        else:
            if body.action == "edit":
                assert body.games is not None
                try:
                    games = validate_result([(g.a, g.b) for g in body.games], common.rules_of(m))
                except InvalidMatchScore as e:
                    raise AppError(
                        422, e.code, "Điểm sửa không hợp lệ.", {"game_no": e.game_no}
                    ) from None
                await self.db.execute(delete(MatchGame).where(MatchGame.match_id == m.id))
                for g in games:
                    self.db.add(
                        MatchGame(
                            match_id=m.id,
                            game_no=g.no,
                            score_a=g.a,
                            score_b=g.b,
                            winner_team=g.winner,
                        )
                    )
                m.winner_team = games[-1].winner
                await self.db.flush()
            await self.confirm_match(m, now)
        await AuditService(self.db).record(
            m.club_id,
            actor,
            "match.resolve",
            "match",
            m.id,
            before,
            {
                "action": body.action,
                "status": m.status,
                "winner_team": m.winner_team,
                "note": body.note,
            },
        )
        return m


def other(team: str) -> str:
    return "B" if team == "A" else "A"


async def auto_confirm(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> dict[str, int]:
    """``match_auto_confirm`` (BR-06-19): past ``confirm_deadline_at``, one team confirmed and
    nobody disputed → confirmed (+ Elo). Nobody confirmed → a ``match.confirm_overdue`` notice
    for the BCM, once. Idempotent: only ``finished`` rows move."""
    now = now or utcnow()
    out = {"confirmed": 0, "overdue": 0}
    async with sm() as db:
        rows = list(
            (
                await db.scalars(
                    select(Match)
                    .where(Match.status == "finished", Match.confirm_deadline_at <= now)
                    .order_by(Match.confirm_deadline_at)
                    .limit(200)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        svc = ConfirmationService(db)
        for m in rows:
            confs = await common.confirmations(db, m.id)
            if len(confs) == 1 and confs[0].decision == "confirm":
                await svc.confirm_match(m, now)
                await AuditService(db).record(
                    m.club_id,
                    SYSTEM,
                    "match.auto_confirm",
                    "match",
                    m.id,
                    {"status": "finished"},
                    {"status": "confirmed", "confirmed_team": confs[0].team},
                )
                out["confirmed"] += 1
            elif not confs and m.confirm_deadline_at is not None:
                if m.confirm_deadline_at > now - OVERDUE_NOTICE_WINDOW:
                    publish(
                        db,
                        "match.confirm_overdue",
                        "match",
                        m.id,
                        {"club_id": str(m.club_id)},
                    )
                    out["overdue"] += 1
        await db.commit()
    return out
