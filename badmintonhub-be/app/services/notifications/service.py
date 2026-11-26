"""NotificationService (MODULES M12): create (idempotent), list, unread counts, read, delete."""

import uuid
from collections.abc import Sequence
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any, Literal

from sqlalchemy import delete, func, or_, select, tuple_, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import new_id, utcnow
from app.core.errors import AppError, not_found
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import Notification, User, UserBlock
from app.schemas.notification import NotificationOut, UnreadCountOut
from app.services.notifications.templates import CATALOG, Rendered, render

# BR-11-19: tab -> categories ("system" only shows under "all").
FILTER_CATEGORIES: dict[str, tuple[str, ...] | None] = {
    "all": None,
    "session_match": ("session", "match"),
    "fund": ("fund",),
    "club": ("club", "social"),
}


@dataclass
class Draft:
    """One notification to create: who, which type, and the values for its template."""

    user_id: uuid.UUID | None  # None = recipient could not be resolved: skipped
    type: str
    params: dict[str, Any] = field(default_factory=dict)
    club_id: uuid.UUID | None = None
    actor_id: uuid.UUID | None = None
    entity: dict[str, str] | None = None
    priority: str | None = None
    dedupe_suffix: str = ""  # distinguishes several notifications of one type for one event
    dedupe_key: str | None = None  # overrides the whole key (e.g. once per session)


def _block_exempt(type_: str) -> bool:
    """BR-11-10: money and role notices still reach a blocker (club duties are not blockable)."""
    spec = CATALOG[type_]
    return spec.category == "fund" or type_ == "role_granted"


def notification_not_found() -> AppError:
    return not_found("NOTIFICATION_NOT_FOUND", "Không tìm thấy thông báo.")


class NotificationService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.collapsed: set[uuid.UUID] = set()  # ids rewritten in place by the last create()

    # ------------------------------------------------------------------ create
    async def create(self, event_id: uuid.UUID, drafts: Sequence[Draft]) -> list[Notification]:
        """Inserts the drafts; returns the rows that are new or were collapsed into (the ids of
        the latter end up in ``self.collapsed``). Idempotent on
        ``dedupe_key = <event_id>:<user_id>:<type>[:suffix]`` (BR-11-12, I-21), so the at-least-once
        outbox can replay an event safely. BR-11-11: the actor is never notified.

        BR-11-04 collapse: a draft whose ``collapse_key`` matches an *unread*, not yet handled
        notification of the same user rewrites that row in place (new text, type, data and
        ``created_at``, push due again) instead of adding a second one. The row takes the new
        ``dedupe_key``; the relay commits the handlers and ``published_at`` together, so only a
        manual replay of the older event could reach it again (and it would only rewrite the
        same row, never add one)."""
        self.collapsed = set()
        drafts = [d for d in drafts if d.user_id is not None and d.user_id != d.actor_id]
        if not drafts:
            return []
        alive = set(
            (
                await self.db.scalars(
                    select(User.id).where(
                        User.id.in_({d.user_id for d in drafts if d.user_id}),
                        User.status == "active",
                    )
                )
            ).all()
        )  # E3: deleted / suspended recipients are skipped
        blocked = await self._blocked_pairs(drafts)
        ids: list[uuid.UUID] = []
        now = utcnow()
        for d in drafts:
            if d.user_id is None or d.user_id not in alive:
                continue
            if (d.user_id, d.actor_id) in blocked and not _block_exempt(d.type):
                continue  # BR-11-10
            r = render(
                d.type,
                d.params,
                club_id=str(d.club_id) if d.club_id else None,
                actor_id=str(d.actor_id) if d.actor_id else None,
                entity=d.entity,
                priority=d.priority,
            )
            key = d.dedupe_key or (
                f"{event_id}:{d.user_id}:{d.type}"
                + (f":{d.dedupe_suffix}" if d.dedupe_suffix else "")
            )
            if r.collapse_key:
                got = await self._collapse(d, r, key, now)
                if got is not False:
                    if got is not None:
                        ids.append(got)
                        self.collapsed.add(got)
                    continue
            stmt = (
                pg_insert(Notification)
                .values(
                    id=new_id(),
                    user_id=d.user_id,
                    category=r.category,
                    type=d.type,
                    title=r.title,
                    body=r.body,
                    data=r.data,
                    club_id=d.club_id,
                    actor_id=d.actor_id,
                    priority=r.priority,
                    collapse_key=r.collapse_key,
                    dedupe_key=key,
                    created_at=now,
                    # push wanted now; the dispatcher decides (quiet hours, prefs, limits)
                    push_due_at=now if r.priority != "low" else None,
                )
                .on_conflict_do_nothing(index_elements=["dedupe_key"])
                .returning(Notification.id)
            )
            new = await self.db.scalar(stmt)
            if new is not None:
                ids.append(new)
        if not ids:
            return []
        rows = await self.db.scalars(select(Notification).where(Notification.id.in_(ids)))
        return list(rows.all())

    async def _collapse(
        self, d: Draft, r: Rendered, key: str, now: datetime
    ) -> uuid.UUID | None | Literal[False]:
        """BR-11-04. Returns the id of the row rewritten in place, ``None`` when this draft is
        already stored (replay), or ``False`` when there is nothing to collapse into."""
        assert d.user_id is not None and r.collapse_key is not None
        # Serialise the creators of one (user, collapse_key) so two events never both insert.
        await self.db.execute(
            select(func.pg_advisory_xact_lock(func.hashtext(f"ntf:{d.user_id}:{r.collapse_key}")))
        )
        if await self.db.scalar(select(Notification.id).where(Notification.dedupe_key == key)):
            return None
        old = await self.db.scalar(
            select(Notification)
            .where(
                Notification.user_id == d.user_id,
                Notification.collapse_key == r.collapse_key,
                Notification.read_at.is_(None),
                Notification.action_state.is_(None),
            )
            .order_by(Notification.created_at.desc())
            .limit(1)
            .with_for_update()
        )
        if old is None:
            return False
        old.category, old.type, old.priority = r.category, d.type, r.priority
        old.title, old.body, old.data = r.title, r.body, r.data
        old.club_id, old.actor_id = d.club_id, d.actor_id
        old.dedupe_key, old.created_at = key, now
        old.pushed_at, old.push_due_at = None, (now if r.priority != "low" else None)
        await self.db.flush()
        return old.id

    async def _blocked_pairs(
        self, drafts: Sequence[Draft]
    ) -> set[tuple[uuid.UUID | None, uuid.UUID | None]]:
        """(recipient, actor) pairs with a block in either direction."""
        pairs = {(d.user_id, d.actor_id) for d in drafts if d.actor_id}
        if not pairs:
            return set()
        users = {u for p in pairs for u in p if u}
        rows = (
            await self.db.execute(
                select(UserBlock.blocker_id, UserBlock.blocked_id).where(
                    or_(UserBlock.blocker_id.in_(users), UserBlock.blocked_id.in_(users))
                )
            )
        ).all()
        have = {(a, b) for a, b in rows}
        return {(u, a) for u, a in pairs if (u, a) in have or (a, u) in have}

    # -------------------------------------------------------------------- read
    def _scope(self, user_id: uuid.UUID, flt: str, club_id: uuid.UUID | None = None) -> list[Any]:
        conds: list[Any] = [Notification.user_id == user_id]
        cats = FILTER_CATEGORIES[flt]
        if cats is not None:
            conds.append(Notification.category.in_(cats))
        if club_id is not None:
            conds.append(Notification.club_id == club_id)
        return conds

    async def page(
        self,
        user_id: uuid.UUID,
        flt: str,
        club_id: uuid.UUID | None,
        page: PageParams,
    ) -> Page[NotificationOut]:
        conds = self._scope(user_id, flt, club_id)
        if page.cursor:
            ts, nid = decode_cursor(page.cursor)
            try:
                conds.append(
                    tuple_(Notification.created_at, Notification.id)
                    < (datetime.fromisoformat(ts), uuid.UUID(nid))
                )
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
        rows = list(
            (
                await self.db.scalars(
                    select(Notification)
                    .where(*conds)
                    .order_by(Notification.created_at.desc(), Notification.id.desc())
                    .limit(page.limit + 1)
                )
            ).all()
        )
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id) if more else None
        return Page(items=[NotificationOut.model_validate(n) for n in rows], next_cursor=nxt)

    async def unread_count(self, user_id: uuid.UUID) -> UnreadCountOut:
        rows = (
            await self.db.execute(
                select(Notification.category, func.count())
                .where(Notification.user_id == user_id, Notification.read_at.is_(None))
                .group_by(Notification.category)
            )
        ).all()
        by = {c: int(n) for c, n in rows}
        return UnreadCountOut(
            total=sum(by.values()),
            session_match=by.get("session", 0) + by.get("match", 0),
            fund=by.get("fund", 0),
            club=by.get("club", 0) + by.get("social", 0),
        )

    async def get(self, user_id: uuid.UUID, notification_id: uuid.UUID) -> Notification:
        n = await self.db.scalar(
            select(Notification).where(
                Notification.id == notification_id, Notification.user_id == user_id
            )
        )
        if n is None:
            raise notification_not_found()
        return n

    # ------------------------------------------------------------------ change
    async def mark_read(self, user_id: uuid.UUID, notification_id: uuid.UUID) -> Notification:
        """Idempotent (UC-11-02 step 5); keeps the first ``read_at``."""
        n = await self.get(user_id, notification_id)
        if n.read_at is None:
            n.read_at = utcnow()
            await self.db.flush()
        return n

    async def read_all(
        self, user_id: uuid.UUID, flt: str, before: datetime | None = None
    ) -> list[uuid.UUID]:
        """BR-11-20: only the active tab, only what existed before ``before`` (default: now)."""
        cutoff = before or utcnow()
        conds = self._scope(user_id, flt)
        conds += [Notification.read_at.is_(None), Notification.created_at <= cutoff]
        res = await self.db.scalars(
            update(Notification)
            .where(*conds)
            .values(read_at=utcnow())
            .returning(Notification.id)
            .execution_options(synchronize_session=False)
        )
        return list(res.all())

    async def delete(self, user_id: uuid.UUID, notification_id: uuid.UUID) -> None:
        """BR-11-21: hard delete."""
        res = await self.db.execute(
            delete(Notification).where(
                Notification.id == notification_id, Notification.user_id == user_id
            )
        )
        if res.rowcount == 0:  # type: ignore[attr-defined]
            raise notification_not_found()
