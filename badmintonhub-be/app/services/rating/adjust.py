"""Manual Elo adjustment (F06 UC-06-07, BR-06-27, F04 ``elo.adjust`` / BR-04-11)."""

import uuid
from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.models import ClubMember, RatingEvent, User
from app.schemas.match import RatingAdjustIn, RatingAdjustOut
from app.services.rating.service import EloService, RatingService, tier_for
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService, permission_denied
from app.services.rbac.step_up import StepUpService

MAX_PER_ADJUST = 200
MAX_PER_30_DAYS = 300
MIN_NOTE = 20


class RatingAdjustService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def adjust(
        self,
        club_id: uuid.UUID,
        target_id: uuid.UUID,
        user: User,
        body: RatingAdjustIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> RatingAdjustOut:
        ctx = await PermissionService(self.db).context(club_id, user.id)
        ctx.require("elo.adjust")
        if ctx.role == "pro_committee" and not ctx.scope.get("can_adjust_elo"):  # ◐ BR-04-11
            raise permission_denied("elo.adjust", "Ban chuyên môn cần được giao quyền chỉnh Elo.")
        if target_id == user.id:  # E1
            raise AppError(403, "SELF_ADJUST_FORBIDDEN", "Không được tự chỉnh Elo của mình.")
        member = await self.db.scalar(
            select(ClubMember.id).where(
                ClubMember.club_id == club_id,
                ClubMember.user_id == target_id,
                ClubMember.status == "active",
            )
        )
        if member is None:
            raise AppError(404, "MEMBER_NOT_FOUND", "Không tìm thấy thành viên.")
        note = body.note.strip()
        if len(note) < MIN_NOTE:  # E3
            raise AppError(
                422,
                "NOTE_REQUIRED",
                f"Cần biên bản ít nhất {MIN_NOTE} ký tự.",
                {"min_length": MIN_NOTE},
            )
        if body.delta == 0:
            raise validation_error("delta", "Mức chỉnh phải khác 0.")
        since = utcnow() - timedelta(days=30)
        used = int(
            await self.db.scalar(
                select(func.coalesce(func.sum(func.abs(RatingEvent.delta)), 0)).where(
                    RatingEvent.user_id == target_id,
                    RatingEvent.reason == "manual_adjust",
                    RatingEvent.created_at >= since,
                )
            )
            or 0
        )
        if abs(body.delta) > MAX_PER_ADJUST or used + abs(body.delta) > MAX_PER_30_DAYS:  # E2
            raise AppError(
                422,
                "RATING_ADJUST_LIMIT",
                f"Mỗi lần chỉnh tối đa {MAX_PER_ADJUST} Elo, "
                f"tổng {MAX_PER_30_DAYS} Elo trong 30 ngày.",
                {"max_per_adjust": MAX_PER_ADJUST, "max_30_days": MAX_PER_30_DAYS, "used": used},
            )
        ch = await step_up.consume(
            user,
            "elo.adjust",
            step_up_token,
            {"club_id": str(club_id), "user_id": str(target_id), **body.model_dump()},
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        season = await RatingService(self.db).current_season()
        pr = await EloService(self.db).ensure_rating(target_id, season, lock=True)
        before = pr.rating
        pr.rating = before + body.delta
        pr.peak_rating = max(pr.peak_rating, pr.rating)
        ev = RatingEvent(
            user_id=target_id,
            season_id=season.id,
            rating_before=before,
            rating_after=pr.rating,
            delta=body.delta,
            reason="manual_adjust",
            adjusted_by=user.id,
            note=note,
        )
        self.db.add(ev)
        await self.db.flush()
        await AuditService(self.db).record(
            club_id,
            actor,
            "rating.adjust",
            "user",
            target_id,
            {"rating": before},
            {"rating": pr.rating, "delta": body.delta, "note": note},
        )
        t0, t1 = tier_for(before), tier_for(pr.rating)
        publish(
            self.db,
            "rating.adjusted",
            "user",
            target_id,
            {"club_id": str(club_id), "delta": body.delta, "note": note, "by": str(user.id)},
        )
        publish(
            self.db,
            "rating.updated",
            "user",
            target_id,
            {"reason": "manual_adjust", "before": before, "after": pr.rating, "delta": body.delta},
        )
        publish(self.db, "leaderboard.updated", "club", club_id, {"reason": "manual_adjust"})
        return RatingAdjustOut(
            user_id=target_id,
            rating_before=before,
            rating_after=pr.rating,
            delta=body.delta,
            note=note,
            tier_before=t0.code,
            tier_after=t1.code,
            created_at=ev.created_at,
        )
