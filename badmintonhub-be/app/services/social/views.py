"""Batch builders for feed payloads (posts, authors, cards, counts) — one query per kind of
data, whatever the page size (NFR-09-01)."""

import uuid
from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass, field

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.permissions import ROLE_LABELS
from app.models import (
    Club,
    ClubMember,
    ClubMemberRole,
    Comment,
    Match,
    MatchGame,
    MatchParticipant,
    PlayerProfile,
    PlayerRating,
    Post,
    PostMedia,
    PostTag,
    Reaction,
    Session,
    SessionRegistration,
    User,
    UserBlock,
    Venue,
)
from app.models.enums import REACTION_KINDS
from app.schemas.feed import (
    CommentCan,
    CommentOut,
    FeedAuthor,
    MatchCard,
    PlayerMini,
    PostCan,
    PostOut,
    SessionCard,
    TaggedUser,
    VenueRef,
)
from app.services.media.service import media_out
from app.services.rating.service import RatingService, tier_for
from app.services.rbac.permissions import MemberContext

DELETED_NAME = "Người dùng đã xoá"
OCCUPYING = ("registered", "checked_in")


def empty_counts() -> dict[str, int]:
    return dict.fromkeys(REACTION_KINDS, 0)


async def blocked_ids(db: AsyncSession, user_id: uuid.UUID) -> set[uuid.UUID]:
    """BR-09-04: users I blocked and users who blocked me."""
    rows = await db.execute(
        select(UserBlock.blocker_id, UserBlock.blocked_id).where(
            or_(UserBlock.blocker_id == user_id, UserBlock.blocked_id == user_id)
        )
    )
    return {b if a == user_id else a for a, b in rows.all()}


@dataclass
class Viewer:
    """Who is looking, with their access in the clubs of the posts on the page."""

    user_id: uuid.UUID
    contexts: dict[uuid.UUID, MemberContext] = field(default_factory=dict)

    def ctx(self, club_id: uuid.UUID) -> MemberContext | None:
        return self.contexts.get(club_id)

    def can(self, club_id: uuid.UUID, key: str) -> bool:
        c = self.contexts.get(club_id)
        return bool(c and c.is_member and c.can(key))


class FeedViews:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    # ------------------------------------------------------------------ authors
    async def authors(
        self, user_ids: Iterable[uuid.UUID], club_ids: Iterable[uuid.UUID] = ()
    ) -> tuple[dict[uuid.UUID, FeedAuthor], dict[tuple[uuid.UUID, uuid.UUID], str]]:
        """Author cards + (club, user) → role for the given clubs."""
        ids = list({u for u in user_ids if u is not None})
        clubs = list(set(club_ids))
        if not ids:
            return {}, {}
        profiles = {
            p.user_id: p
            for p in await self.db.scalars(
                select(PlayerProfile).where(PlayerProfile.user_id.in_(ids))
            )
        }
        users = {u.id: u for u in await self.db.scalars(select(User).where(User.id.in_(ids)))}
        season = await RatingService(self.db).current_season()
        ratings = dict(
            (
                await self.db.execute(
                    select(PlayerRating.user_id, PlayerRating.rating).where(
                        PlayerRating.user_id.in_(ids), PlayerRating.season_id == season.id
                    )
                )
            ).all()
        )
        roles: dict[tuple[uuid.UUID, uuid.UUID], str] = {}
        if clubs:
            for cid, uid, role in (
                await self.db.execute(
                    select(ClubMember.club_id, ClubMember.user_id, ClubMemberRole.role)
                    .outerjoin(
                        ClubMemberRole,
                        (ClubMemberRole.club_member_id == ClubMember.id)
                        & ClubMemberRole.revoked_at.is_(None),
                    )
                    .where(
                        ClubMember.club_id.in_(clubs),
                        ClubMember.user_id.in_(ids),
                        ClubMember.status == "active",
                    )
                )
            ).all():
                roles[(cid, uid)] = role or "member"
        out: dict[uuid.UUID, FeedAuthor] = {}
        for uid in ids:
            u, p = users.get(uid), profiles.get(uid)
            deleted = u is None or u.status == "deleted"
            name = DELETED_NAME if deleted else ((p.display_name or p.full_name) if p else None)
            r = ratings.get(uid)
            out[uid] = FeedAuthor(
                id=uid,
                display_name=name or (u.full_name if u else None) or "Thành viên",
                avatar_key=None if deleted or p is None else p.avatar_key,
                rating=None if deleted else r,
                tier=tier_for(r).name if r is not None and not deleted else None,
                deleted=deleted,
            )
        return out, roles

    @staticmethod
    def with_role(
        a: FeedAuthor, club_id: uuid.UUID, roles: dict[tuple[uuid.UUID, uuid.UUID], str]
    ) -> FeedAuthor:
        if a.id is None:
            return a
        role = roles.get((club_id, a.id))
        return a.model_copy(update={"role": role, "role_label": ROLE_LABELS.get(role or "")})

    # -------------------------------------------------------------------- cards
    async def match_cards(self, posts: list[Post]) -> dict[uuid.UUID, MatchCard]:
        ids = list({p.match_id for p in posts if p.match_id})
        if not ids:
            return {}
        matches = {m.id: m for m in await self.db.scalars(select(Match).where(Match.id.in_(ids)))}
        parts: dict[uuid.UUID, list[MatchParticipant]] = defaultdict(list)
        for mp in await self.db.scalars(
            select(MatchParticipant)
            .where(MatchParticipant.match_id.in_(ids))
            .order_by(MatchParticipant.team, MatchParticipant.position)
        ):
            parts[mp.match_id].append(mp)
        games: dict[uuid.UUID, list[MatchGame]] = defaultdict(list)
        for g in await self.db.scalars(
            select(MatchGame).where(MatchGame.match_id.in_(ids)).order_by(MatchGame.game_no)
        ):
            games[g.match_id].append(g)
        names, _ = await self.authors([mp.user_id for ps in parts.values() for mp in ps])
        venues = dict(
            (
                await self.db.execute(
                    select(Match.id, Venue.name)
                    .join(Session, Session.id == Match.session_id)
                    .join(Venue, Venue.id == Session.venue_id)
                    .where(Match.id.in_(ids))
                )
            ).all()
        )
        out: dict[uuid.UUID, MatchCard] = {}
        for p in posts:
            m = matches.get(p.match_id) if p.match_id else None
            if m is None:
                continue
            ps, gs = parts[m.id], games[m.id]

            def mini(team: str, ps: list[MatchParticipant] = ps) -> list[PlayerMini]:
                return [
                    PlayerMini(id=x.user_id, display_name=names[x.user_id].display_name)
                    for x in ps
                    if x.team == team and x.user_id in names
                ]

            wa = sum(1 for g in gs if g.winner_team == "A")
            wb = sum(1 for g in gs if g.winner_team == "B")
            mine = next((x for x in ps if x.user_id == p.author_id), None)
            out[p.id] = MatchCard(
                id=m.id,
                event_type=m.event_type,
                status=m.status,
                team_a=mini("A"),
                team_b=mini("B"),
                winner_team=m.winner_team,
                score=f"{wa}–{wb}",
                games=[f"{g.score_a}–{g.score_b}" for g in gs],
                author_delta=mine.delta if mine else None,
                played_at=m.ended_at or m.started_at,
                venue_name=venues.get(m.id),
            )
        return out

    async def session_cards(self, posts: list[Post]) -> dict[uuid.UUID, SessionCard]:
        ids = list({p.session_id for p in posts if p.session_id})
        if not ids:
            return {}
        sessions = {
            s.id: s for s in await self.db.scalars(select(Session).where(Session.id.in_(ids)))
        }
        taken = dict(
            (
                await self.db.execute(
                    select(SessionRegistration.session_id, func.count())
                    .where(
                        SessionRegistration.session_id.in_(ids),
                        SessionRegistration.status.in_(OCCUPYING),
                    )
                    .group_by(SessionRegistration.session_id)
                )
            ).all()
        )
        return {
            p.id: SessionCard(
                id=s.id,
                title=s.title,
                start_at=s.start_at,
                slots_taken=int(taken.get(s.id, 0)),
                slots_total=s.capacity,
                price_per_person=s.fixed_fee,
            )
            for p in posts
            if p.session_id and (s := sessions.get(p.session_id))
        }

    async def reaction_counts(
        self, target_type: str, ids: list[uuid.UUID]
    ) -> dict[uuid.UUID, dict[str, int]]:
        out: dict[uuid.UUID, dict[str, int]] = {i: empty_counts() for i in ids}
        if not ids:
            return out
        for tid, kind, n in (
            await self.db.execute(
                select(Reaction.target_id, Reaction.kind, func.count())
                .where(Reaction.target_type == target_type, Reaction.target_id.in_(ids))
                .group_by(Reaction.target_id, Reaction.kind)
            )
        ).all():
            out[tid][kind] = int(n)
        return out

    async def my_reactions(
        self, user_id: uuid.UUID, target_type: str, ids: list[uuid.UUID]
    ) -> dict[uuid.UUID, str]:
        if not ids:
            return {}
        return dict(
            (
                await self.db.execute(
                    select(Reaction.target_id, Reaction.kind).where(
                        Reaction.user_id == user_id,
                        Reaction.target_type == target_type,
                        Reaction.target_id.in_(ids),
                    )
                )
            ).all()
        )

    # -------------------------------------------------------------------- posts
    async def posts(self, posts: list[Post], viewer: Viewer) -> list[PostOut]:
        if not posts:
            return []
        ids = [p.id for p in posts]
        club_ids = {p.club_id for p in posts}
        clubs = dict(
            (await self.db.execute(select(Club.id, Club.name).where(Club.id.in_(club_ids)))).all()
        )
        media: dict[uuid.UUID, list[PostMedia]] = defaultdict(list)
        for m in await self.db.scalars(
            select(PostMedia)
            .where(PostMedia.post_id.in_(ids))
            .order_by(PostMedia.sort_order, PostMedia.created_at)
        ):
            assert m.post_id is not None
            media[m.post_id].append(m)
        tags: dict[uuid.UUID, list[uuid.UUID]] = defaultdict(list)
        for t in await self.db.scalars(select(PostTag).where(PostTag.post_id.in_(ids))):
            tags[t.post_id].append(t.user_id)
        people = {p.author_id for p in posts} | {u for ts in tags.values() for u in ts}
        authors, roles = await self.authors(people, club_ids)
        venue_ids = {p.venue_id for p in posts if p.venue_id}
        venues = (
            dict(
                (
                    await self.db.execute(
                        select(Venue.id, Venue.name).where(Venue.id.in_(venue_ids))
                    )
                ).all()
            )
            if venue_ids
            else {}
        )
        matches = await self.match_cards(posts)
        sessions = await self.session_cards(posts)
        counts = await self.reaction_counts("post", ids)
        mine = await self.my_reactions(viewer.user_id, "post", ids)
        out = []
        for p in posts:
            ms = media[p.id]
            is_author = p.author_id == viewer.user_id
            member = viewer.can(p.club_id, "feed.view")
            published = p.status == "published"
            out.append(
                PostOut(
                    id=p.id,
                    club_id=p.club_id,
                    club_name=clubs.get(p.club_id, "CLB"),
                    type=p.type,
                    body=p.body,
                    status=p.status,
                    visibility=p.visibility,
                    allow_comments=p.allow_comments,
                    pinned=p.pinned,
                    pinned_until=p.pinned_until,
                    created_at=p.created_at,
                    edited_at=p.edited_at,
                    author=self.with_role(authors[p.author_id], p.club_id, roles),
                    media=[media_out(m) for m in ms],
                    processing=any(m.status in ("uploading", "processing") for m in ms),
                    media_failed=any(m.status == "failed" for m in ms),
                    match=matches.get(p.id),
                    venue=VenueRef(id=p.venue_id, name=venues[p.venue_id])
                    if p.venue_id in venues and p.venue_id
                    else None,
                    session=sessions.get(p.id),
                    tagged=[
                        TaggedUser(
                            id=u,
                            display_name=authors[u].display_name,
                            is_member=(p.club_id, u) in roles,
                        )
                        for u in tags[p.id]
                        if u in authors
                    ],
                    reaction_count=p.reaction_count,
                    reactions=counts[p.id],
                    my_reaction=mine.get(p.id),
                    comment_count=p.comment_count,
                    hidden_reason=p.hidden_reason if p.status == "hidden" else None,
                    can=PostCan(
                        edit=is_author and member,
                        delete=is_author or viewer.can(p.club_id, "feed.moderate"),
                        pin=published and viewer.can(p.club_id, "feed.pin"),
                        hide=viewer.can(p.club_id, "feed.moderate"),
                        comment=published
                        and p.allow_comments
                        and viewer.can(p.club_id, "feed.comment"),
                        react=published and viewer.can(p.club_id, "feed.react"),
                        report=not is_author and published,
                    ),
                )
            )
        return out

    # ----------------------------------------------------------------- comments
    async def comments(
        self,
        rows: list[Comment],
        post: Post,
        viewer: Viewer,
        replies: dict[uuid.UUID, list[Comment]] | None = None,
    ) -> list[CommentOut]:
        replies = replies or {}
        all_rows = rows + [r for rs in replies.values() for r in rs]
        if not all_rows:
            return []
        authors, roles = await self.authors({c.author_id for c in all_rows}, [post.club_id])
        ids = [c.id for c in all_rows]
        mine = await self.my_reactions(viewer.user_id, "comment", ids)
        moderator = viewer.can(post.club_id, "feed.moderate")
        can_comment = (
            post.status == "published"
            and post.allow_comments
            and viewer.can(post.club_id, "feed.comment")
        )

        def one(c: Comment) -> CommentOut:
            own = c.author_id == viewer.user_id
            deleted = c.deleted_at is not None
            hidden = c.status == "hidden"
            shown = not deleted and (not hidden or own or moderator)
            subs = replies.get(c.id, [])
            return CommentOut(
                id=c.id,
                post_id=c.post_id,
                parent_id=c.parent_id,
                author=self.with_role(authors[c.author_id], post.club_id, roles),
                is_post_author=c.author_id == post.author_id,
                body=c.body if shown else None,
                deleted=deleted,
                hidden=hidden,
                edited=c.edited_at is not None,
                reaction_count=c.reaction_count,
                my_reaction=mine.get(c.id),
                reply_count=c.reply_count,
                replies=[one(r) for r in subs],
                more_replies=max(0, c.reply_count - len(subs)) if c.parent_id is None else 0,
                created_at=c.created_at,
                can=CommentCan(
                    edit=own and not deleted and viewer.can(post.club_id, "feed.comment"),
                    delete=not deleted and (own or moderator),
                    hide=not deleted and not hidden and moderator and not own,
                    report=not deleted and not own,
                    reply=can_comment and not deleted,
                ),
            )

        return [one(c) for c in rows]
