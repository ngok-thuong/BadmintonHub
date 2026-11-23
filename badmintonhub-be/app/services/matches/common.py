"""Shared bits of the matches module (M7): errors, loaders, engine replay, read models."""

import uuid
from collections.abc import Sequence

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import (
    AuthSession,
    Match,
    MatchConfirmation,
    MatchGame,
    MatchParticipant,
    PlayerProfile,
    PlayerRating,
    ScoreEvent,
)
from app.models.enums import DERIVED_EVENT_KINDS
from app.schemas.match import (
    ConfirmationOut,
    EloPreviewOut,
    GameOut,
    LiveStateOut,
    MatchOut,
    ParticipantOut,
)
from app.services.matches.scoring import EventIn, Rules, ScoringEngine
from app.services.rating.elo import Preview, preview, round_half_away
from app.services.rating.service import RatingService
from app.services.rbac.permissions import MemberContext

PLAYING = ("live", "paused")
OPEN_FOR_SCORING = ("scheduled", "live", "paused")
# ◐ of F04 §2.2 match.score: chairman / pro_committee score any match of the club, members only
# the matches where they are ``scorer_id``.
SCORE_ADMIN_ROLES = ("chairman", "pro_committee")

_STATUS_FOR = {
    "SEQ_GAP": 409,
    "SEQ_CONFLICT": 409,
    "SCORE_STATE_MISMATCH": 422,
    "MATCH_FINISHED": 409,
    "MATCH_PAUSED": 409,
    "NOTHING_TO_UNDO": 409,
    "INVALID_EVENT": 422,
    "ALREADY_CONFIRMED": 409,
}


def http_status(code: str) -> int:
    return _STATUS_FOR.get(code, 422)


def match_not_found() -> AppError:
    return AppError(404, "MATCH_NOT_FOUND", "Không tìm thấy trận.")


def not_scorer() -> AppError:
    return AppError(403, "NOT_SCORER", "Bạn không phải người ghi điểm của trận này.")


def scorer_conflict() -> AppError:
    return AppError(
        409,
        "SCORER_CONFLICT",
        "Khoá ghi điểm đang ở thiết bị khác. Chuyển khoá trước khi ghi điểm.",
    )


def is_score_admin(ctx: MemberContext) -> bool:
    return ctx.is_member and ctx.role in SCORE_ADMIN_ROLES and ctx.can("match.score")


def rules_of(m: Match) -> Rules:
    return Rules(best_of=m.best_of, points_to_win=m.points_to_win, point_cap=m.point_cap)


async def load(db: AsyncSession, match_id: uuid.UUID, *, lock: bool = False) -> Match:
    q = select(Match).where(Match.id == match_id)
    if lock:
        q = q.with_for_update().execution_options(populate_existing=True)
    m = await db.scalar(q)
    if m is None:
        raise match_not_found()
    return m


async def participants(db: AsyncSession, match_id: uuid.UUID) -> list[MatchParticipant]:
    return list(
        (
            await db.scalars(
                select(MatchParticipant)
                .where(MatchParticipant.match_id == match_id)
                .order_by(MatchParticipant.team, MatchParticipant.position)
            )
        ).all()
    )


async def confirmations(db: AsyncSession, match_id: uuid.UUID) -> list[MatchConfirmation]:
    return list(
        (
            await db.scalars(
                select(MatchConfirmation)
                .where(MatchConfirmation.match_id == match_id)
                .order_by(MatchConfirmation.team)
            )
        ).all()
    )


async def games(db: AsyncSession, match_id: uuid.UUID) -> list[MatchGame]:
    return list(
        (
            await db.scalars(
                select(MatchGame).where(MatchGame.match_id == match_id).order_by(MatchGame.game_no)
            )
        ).all()
    )


async def client_events(db: AsyncSession, match_id: uuid.UUID) -> list[ScoreEvent]:
    return list(
        (
            await db.scalars(
                select(ScoreEvent)
                .where(ScoreEvent.match_id == match_id, ScoreEvent.kind.not_in(DERIVED_EVENT_KINDS))
                .order_by(ScoreEvent.seq)
            )
        ).all()
    )


def to_input(e: ScoreEvent) -> EventIn:
    return EventIn(e.seq, e.kind, e.team, e.reverts_seq)  # type: ignore[arg-type]


async def replay(db: AsyncSession, m: Match) -> ScoringEngine:
    return ScoringEngine.replay(rules_of(m), [to_input(e) for e in await client_events(db, m.id)])


async def device_of(db: AsyncSession, auth_session_id: uuid.UUID | None) -> uuid.UUID | None:
    """The device of the caller's login session (``auth_sessions.device_id``), used as the
    scoring-lock key (BR-06-14)."""
    if auth_session_id is None:
        return None
    return await db.scalar(select(AuthSession.device_id).where(AuthSession.id == auth_session_id))


async def profiles_of(
    db: AsyncSession, user_ids: Sequence[uuid.UUID]
) -> dict[uuid.UUID, PlayerProfile]:
    if not user_ids:
        return {}
    return {
        p.user_id: p
        for p in (
            await db.scalars(select(PlayerProfile).where(PlayerProfile.user_id.in_(list(user_ids))))
        ).all()
    }


async def ratings_rows(
    db: AsyncSession, user_ids: Sequence[uuid.UUID]
) -> dict[uuid.UUID, PlayerRating]:
    if not user_ids:
        return {}
    season = await RatingService(db).current_season()
    return {
        r.user_id: r
        for r in (
            await db.scalars(
                select(PlayerRating).where(
                    PlayerRating.season_id == season.id, PlayerRating.user_id.in_(list(user_ids))
                )
            )
        ).all()
    }


async def current_ratings(db: AsyncSession, user_ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, int]:
    """Current-season Elo, falling back to ``self_assessed_rating`` (or 1.200) for players who
    have no rating row yet (UC-06-06 E2 creates it when the Elo is applied)."""
    rows = await ratings_rows(db, user_ids)
    out = {u: r.rating for u, r in rows.items()}
    missing = [u for u in user_ids if u not in out]
    if missing:
        for u, p in (await profiles_of(db, missing)).items():
            out[u] = p.self_assessed_rating or 1200
        for u in missing:
            out.setdefault(u, 1200)
    return out


def display_name(p: PlayerProfile | None) -> str | None:
    return (p.display_name or p.full_name) if p else None


def preview_out(p: Preview) -> EloPreviewOut:
    pct_a = round_half_away(p.expected_a * 100)
    return EloPreviewOut(
        sum_a=p.sum_a,
        sum_b=p.sum_b,
        avg_a=p.avg_a,
        avg_b=p.avg_b,
        diff=round_half_away(abs(p.avg_a - p.avg_b)),
        expected_a=round(p.expected_a, 4),
        win_pct_a=pct_a,
        win_pct_b=100 - pct_a,
        delta_if_a_wins=p.delta_if_a_wins,
        delta_if_b_wins=p.delta_if_b_wins,
        label=p.label,
    )


def state_out(eng: ScoringEngine) -> LiveStateOut:
    s = eng.state
    return LiveStateOut(
        game_no=s.game_no,
        score_a=s.score_a,
        score_b=s.score_b,
        server_team=s.server,
        server_side=s.server_side,
        server_position=s.server_position,
        receiver_position=s.receiver_position,
        games=[GameOut(no=g.no, a=g.a, b=g.b, w=g.winner) for g in s.games],
        games_won_a=s.games_won("A"),
        games_won_b=s.games_won("B"),
        phase=eng.phase,
        paused=s.paused,
        a_on_left=s.a_on_left,
        break_seconds=s.break_seconds,
        can_undo=eng.can_undo,
        undo_target_seq=eng.undo_target,
    )


async def match_out(db: AsyncSession, m: Match, *, engine: ScoringEngine | None = None) -> MatchOut:
    parts = await participants(db, m.id)
    uids = [p.user_id for p in parts]
    profiles = await profiles_of(db, uids)
    rows = await ratings_rows(db, uids)
    confs = await confirmations(db, m.id)
    if engine is None and (m.last_seq > 0 or m.status in PLAYING):
        engine = await replay(db, m)
    pv = None
    if m.is_ranked and m.status not in ("confirmed", "void"):
        now = await current_ratings(db, uids)
        pv = preview_out(
            preview(
                [now[p.user_id] for p in parts if p.team == "A"],
                [now[p.user_id] for p in parts if p.team == "B"],
                m.k_factor,
            )
        )
    return MatchOut(
        id=m.id,
        session_id=m.session_id,
        club_id=m.club_id,
        event_type=m.event_type,
        is_ranked=m.is_ranked,
        best_of=m.best_of,
        points_to_win=m.points_to_win,
        point_cap=m.point_cap,
        court_label=m.court_label,
        scorer_id=m.scorer_id,
        scorer_locked=m.scorer_device_id is not None,
        status=m.status,
        winner_team=m.winner_team,
        started_at=m.started_at,
        ended_at=m.ended_at,
        k_factor=m.k_factor,
        expected_a=float(m.expected_a) if m.expected_a is not None else None,
        end_reason=m.end_reason,
        confirm_deadline_at=m.confirm_deadline_at,
        confirmed_at=m.confirmed_at,
        void_reason=m.void_reason,
        last_seq=m.last_seq,
        created_by=m.created_by,
        created_at=m.created_at,
        participants=[
            ParticipantOut(
                user_id=p.user_id,
                display_name=display_name(profiles.get(p.user_id)),
                avatar_key=(pr.avatar_key if (pr := profiles.get(p.user_id)) else None),
                gender=(pr.gender if pr else None),
                rating=(rows[p.user_id].rating if p.user_id in rows else None),
                provisional=bool(rows[p.user_id].provisional_left) if p.user_id in rows else True,
                team=p.team,
                position=p.position,
                rating_before=p.rating_before,
                rating_after=p.rating_after,
                delta=p.delta,
            )
            for p in parts
        ],
        games=[
            GameOut(no=g.game_no, a=g.score_a, b=g.score_b, w=g.winner_team)
            for g in await games(db, m.id)
        ],
        state=state_out(engine) if engine is not None else None,
        confirmations=[
            ConfirmationOut(
                team=c.team,
                user_id=c.user_id,
                display_name=display_name(profiles.get(c.user_id)),
                method=c.method,
                decision=c.decision,
                note=c.note,
                created_at=c.created_at,
            )
            for c in confs
        ],
        preview=pv,
    )
