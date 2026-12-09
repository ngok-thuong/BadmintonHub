from fastapi import APIRouter, Depends

from app.api.v1.endpoints import (
    auth,
    bookings,
    catalog,
    clubs,
    feed,
    fund,
    fund_debt,
    fund_expense,
    fund_payments,
    health,
    invites,
    matches,
    me,
    media,
    members,
    notifications,
    players,
    roles,
    sessions,
    venues,
    webhooks_email,
    ws,
)
from app.core.throttle import global_rate_limit

# O-2: one global per-user / per-IP limit in front of every /api/v1 route.
api_router = APIRouter(dependencies=[Depends(global_rate_limit)])
api_router.include_router(health.router, tags=["health"])
api_router.include_router(auth.router)
api_router.include_router(me.router)
api_router.include_router(webhooks_email.router)
api_router.include_router(catalog.router)
# Sprint 2: clubs, members, roles/audit (F03, F04)
api_router.include_router(clubs.router)
api_router.include_router(members.router)
api_router.include_router(roles.router)
# Sprint 3: venues catalogue, sessions, invites (F05, F07 core, F10)
api_router.include_router(venues.router)
api_router.include_router(sessions.router)
api_router.include_router(invites.router)
# P1-1: court booking, fixed club holds, reviews, open sessions (F07)
api_router.include_router(bookings.router)
# P1-2: feed, media uploads, reports (F09) + avatar upload (F02)
api_router.include_router(media.router)
api_router.include_router(feed.router)
# Sprint 4: club fund (F08) and session settlement (F05 UC-05-10)
api_router.include_router(fund.router)
api_router.include_router(fund_payments.router)
api_router.include_router(fund_expense.router)
api_router.include_router(fund_debt.router)
# Sprint 5: matches, live scoring, Elo, leaderboard (F06)
api_router.include_router(matches.router)
# T-2: player stats, Elo / match history, public profiles (F02 UC-02-01/03/04)
api_router.include_router(players.router)
# Sprint 6: notification centre (F11)
api_router.include_router(notifications.router)
api_router.include_router(ws.router)
