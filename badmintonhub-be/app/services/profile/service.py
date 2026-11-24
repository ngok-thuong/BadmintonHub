"""Profile module (M2): player profile, onboarding (F01 UC-01-04/05), settings (F02)."""

import unicodedata
import uuid
from datetime import date
from typing import Any

from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.models import PlayerProfile, User, UserConsent, UserSettings
from app.models.enums import SELF_ASSESSED_RATINGS
from app.models.profile import DEFAULT_NOTIFY
from app.services.rating.service import RatingService

DEFAULT_SKIPPED_RATING = 1200  # BR-01-18
RESERVED_NAMES = {"smashclub", "admin", "chủ nhiệm", "chu nhiem", "administrator"}
# Minimal deny-list; real list is maintained by ops (BR-01-16, BR-02-11).
BANNED_WORDS = {"dm", "đm", "vcl", "cc", "lồn", "cặc", "đéo"}


def clean_name(value: str, field: str, lo: int, hi: int) -> str:
    v = unicodedata.normalize("NFC", " ".join(value.split()))
    if not (lo <= len(v) <= hi):
        raise validation_error(field, f"Độ dài {lo}–{hi} ký tự.")
    low = v.lower()
    if low in RESERVED_NAMES or any(w in low.split() for w in BANNED_WORDS):
        raise AppError(
            422,
            "DISPLAY_NAME_NOT_ALLOWED",
            "Tên này không được phép sử dụng.",
            {"field": field},
        )
    return v


def default_display_name(full_name: str) -> str:
    """BR-01-16: display_name = last given name (≤ 20 chars)."""
    return full_name.split()[-1][:20]


class ProfileService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    # ------------------------------------------------------------ account setup
    async def init_user(self, user_id: uuid.UUID, full_name: str | None = None) -> None:
        """Called by identity when a user is created: default settings, empty profile,
        terms/privacy consent (BR-01-30)."""
        name = None
        if full_name:
            try:
                name = clean_name(full_name, "full_name", 2, 50)
            except AppError:
                name = None  # provider name is untrusted; onboarding will ask
        self.db.add(UserSettings(user_id=user_id, notify=dict(DEFAULT_NOTIFY)))
        self.db.add(
            PlayerProfile(
                user_id=user_id,
                full_name=name,
                display_name=default_display_name(name) if name else None,
            )
        )
        self.db.add(UserConsent(user_id=user_id, document="terms", version=settings.terms_version))
        self.db.add(
            UserConsent(user_id=user_id, document="privacy", version=settings.privacy_version)
        )
        await self.db.flush()

    async def profile(self, user_id: uuid.UUID) -> PlayerProfile:
        p = await self.db.get(PlayerProfile, user_id)
        if p is None:  # users created before profiles existed
            p = PlayerProfile(user_id=user_id)
            self.db.add(p)
            await self.db.flush()
        return p

    async def settings(self, user_id: uuid.UUID) -> UserSettings:
        s = await self.db.get(UserSettings, user_id)
        if s is None:
            s = UserSettings(user_id=user_id, notify=dict(DEFAULT_NOTIFY))
            self.db.add(s)
            await self.db.flush()
        return s

    async def onboarding_step(self, user_id: uuid.UUID) -> str:
        p = await self.db.get(PlayerProfile, user_id)
        return "done" if p is not None and p.onboarded_at is not None else "profile"

    # --------------------------------------------------------------- onboarding
    async def submit_onboarding(
        self,
        user_id: uuid.UUID,
        *,
        full_name: str | None,
        self_assessed_rating: int | None,
        events: list[str],
        handedness: str | None,
        areas: list[str],
        time_slots: list[str],
    ) -> PlayerProfile:
        p = await self.profile(user_id)
        if p.onboarded_at is not None:
            raise AppError(409, "ALREADY_ONBOARDED", "Bạn đã hoàn tất hồ sơ.")
        if full_name is not None and full_name.strip():
            p.full_name = clean_name(full_name, "full_name", 2, 50)
            if not p.display_name:
                p.display_name = default_display_name(p.full_name)
        if not p.full_name:
            raise validation_error("full_name", "Bắt buộc.", "Vui lòng nhập họ và tên.")
        # Email / phone accounts have no provider name: the account name (``/auth/me``,
        # ``UserOut.full_name``) comes from onboarding.
        user = await self.db.get(User, user_id)
        if user is not None and not user.full_name:
            user.full_name = p.full_name
        if self_assessed_rating is None:
            rating, p.needs_rating_review = DEFAULT_SKIPPED_RATING, True
        elif self_assessed_rating not in SELF_ASSESSED_RATINGS:
            raise validation_error("self_assessed_rating", "Phải là 1000, 1200, 1350 hoặc 1500.")
        else:
            rating, p.needs_rating_review = self_assessed_rating, False
        p.self_assessed_rating = rating
        p.events = sorted(set(events))
        p.handedness = handedness
        p.areas = list(dict.fromkeys(areas))
        p.time_slots = sorted(set(time_slots))
        p.onboarded_at = utcnow()
        await RatingService(self.db).init_rating(user_id, rating)
        publish(self.db, "onboarding.profile_completed", "user", user_id, {"rating": rating})
        return p

    async def complete_onboarding(self, user_id: uuid.UUID, club_choice: str) -> None:
        p = await self.profile(user_id)
        if p.onboarded_at is None:
            raise AppError(403, "ONBOARDING_REQUIRED", "Vui lòng hoàn tất hồ sơ chơi cầu trước.")
        if p.onboarding_completed_at is None:
            p.onboarding_completed_at = utcnow()
            p.onboarding_club_choice = club_choice
            publish(self.db, "onboarding.completed", "user", user_id, {"club_choice": club_choice})
        await self.db.flush()

    # ------------------------------------------------------------------ profile
    async def update_profile(self, user_id: uuid.UUID, changes: dict[str, Any]) -> PlayerProfile:
        p = await self.profile(user_id)
        if "full_name" in changes and changes["full_name"] is not None:
            p.full_name = clean_name(changes["full_name"], "full_name", 2, 50)
        if "display_name" in changes and changes["display_name"] is not None:
            p.display_name = clean_name(changes["display_name"], "display_name", 1, 20)
        for f in ("bio", "racket", "gender", "handedness"):
            if f in changes:
                v = changes[f]
                p.__setattr__(f, v.strip() if isinstance(v, str) else v)
        if "birth_date" in changes:
            bd: date | None = changes["birth_date"]
            if bd is not None:
                today = date.today()
                age = today.year - bd.year - ((today.month, today.day) < (bd.month, bd.day))
                if bd > today or age < 13:  # BR-02-29
                    raise validation_error("birth_date", "Tuổi tối thiểu là 13.")
            p.birth_date = bd
        for f in ("events", "time_slots"):
            if f in changes and changes[f] is not None:
                p.__setattr__(f, sorted(set(changes[f])))
        if "areas" in changes and changes["areas"] is not None:
            p.areas = list(dict.fromkeys(changes["areas"]))
        if "self_assessed_rating" in changes and changes["self_assessed_rating"] is not None:
            r = changes["self_assessed_rating"]
            if r not in SELF_ASSESSED_RATINGS:
                raise validation_error(
                    "self_assessed_rating", "Phải là 1000, 1200, 1350 hoặc 1500."
                )
            if p.onboarded_at is not None:
                await RatingService(self.db).init_rating(user_id, r)  # BR-02-05 lock inside
            p.self_assessed_rating = r
            p.needs_rating_review = False
        await self.db.flush()
        publish(self.db, "profile.updated", "user", user_id, {"fields": sorted(changes)})
        return p

    async def update_settings(self, user_id: uuid.UUID, changes: dict[str, Any]) -> UserSettings:
        s = await self.settings(user_id)
        if "notify" in changes and changes["notify"] is not None:
            patch = changes.pop("notify")
            current = {**DEFAULT_NOTIFY, **(s.notify or {})}
            quiet = {**DEFAULT_NOTIFY["quiet_hours"], **(current.get("quiet_hours") or {})}
            quiet.update(patch.pop("quiet_hours", None) or {})
            merged = {**current, **patch, "quiet_hours": quiet}
            # BR-02-17: club & system cannot be turned off in MVP.
            merged["club"] = merged["system"] = True
            s.notify = merged
        for k, v in changes.items():
            if v is not None:
                s.__setattr__(k, v)
        await self.db.flush()
        return s
