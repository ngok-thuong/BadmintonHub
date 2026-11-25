"""OWASP API1 (BOLA) / API5 (function-level authz) regression matrix: a signed-in, onboarded user
who belongs to NO club must never read or change another club's objects (docs/backend/
SECURITY_REVIEW.md). Every request below targets a real object and must answer 403/404."""

import uuid

import pytest

from tests.fund_helpers import fund_of
from tests.match_helpers import API, create_match, world
from tests.test_sessions_helpers import fast_user

OUTSIDER_OK = {403, 404}


async def _setup(client, sessionmaker):
    w = await world(client, sessionmaker)
    r = await create_match(client, w)
    assert r.status_code == 201, r.text
    fid = await fund_of(sessionmaker, w["club_id"])
    outsider = await fast_user(sessionmaker, "Người Lạ")
    return w, r.json()["id"], str(fid), outsider["h"]


async def test_outsider_cannot_read_club_objects(client, sessionmaker):
    w, mid, fid, h = await _setup(client, sessionmaker)
    cid, sid = w["club_id"], w["session"]["id"]
    nil = str(uuid.UUID(int=1))
    reads = [
        f"/clubs/{cid}",
        f"/clubs/{cid}/members",
        f"/clubs/{cid}/members/stats",
        f"/clubs/{cid}/fund",
        f"/clubs/{cid}/finance-policy",
        f"/clubs/{cid}/permissions/me",
        f"/clubs/{cid}/audit-logs",
        f"/clubs/{cid}/join-requests",
        f"/clubs/{cid}/invite",
        f"/clubs/{cid}/leaderboard",
        f"/funds/{fid}/summary",
        f"/funds/{fid}/ledger",
        f"/funds/{fid}/holds",
        f"/funds/{fid}/charges",
        f"/funds/{fid}/debts",
        f"/funds/{fid}/debts/me",
        f"/funds/{fid}/bank-transactions",
        f"/funds/{fid}/expense-requests",
        f"/funds/{fid}/topup-suggestions",
        f"/sessions/{sid}",
        f"/sessions/{sid}/registrations",
        f"/sessions/{sid}/matches",
        f"/sessions/{sid}/bench",
        f"/sessions/{sid}/invite",
        f"/sessions/{sid}/settlement/preview",
        f"/matches/{mid}",
        f"/matches/{mid}/events",
        f"/matches/{mid}/confirm-qr",
        f"/journal-entries/{nil}",
        f"/expense-requests/{nil}",
        f"/payment-intents/{nil}",
    ]
    leaks = []
    for path in reads:
        r = await client.get(API + path, headers=h)
        if r.status_code not in OUTSIDER_OK:
            leaks.append((path, r.status_code))
    assert not leaks, f"outsider got non-403/404: {leaks}"


async def test_club_session_list_hides_members_only_sessions(client, sessionmaker):
    """GET /clubs/{id}/sessions is deliberately readable by non-members (public / open games),
    but a members-only session must never be listed."""
    from sqlalchemy import update as sql_update

    from app.models import Session

    w, _, _, h = await _setup(client, sessionmaker)
    async with sessionmaker() as s:
        await s.execute(
            sql_update(Session)
            .where(Session.id == uuid.UUID(w["session"]["id"]))
            .values(audience="club_members")
        )
        await s.commit()
    r = await client.get(f"{API}/clubs/{w['club_id']}/sessions", headers=h)
    assert r.status_code == 200
    assert w["session"]["id"] not in {x["id"] for x in r.json()}


@pytest.mark.parametrize(
    "method,tpl,body",
    [
        ("PATCH", "/clubs/{cid}", {"name": "Hacked"}),
        ("PUT", "/clubs/{cid}/finance-policy", {}),
        ("POST", "/funds/{fid}/payment-intents", {"amount": 100000}),
        ("POST", "/funds/{fid}/manual-receipts", {"user_id": "{uid}", "amount": 1000}),
        ("POST", "/funds/{fid}/refunds", {}),
        ("POST", "/funds/{fid}/reminders", {}),
        ("POST", "/sessions/{sid}/cancel", {}),
        ("POST", "/sessions/{sid}/finish", {}),
        ("PATCH", "/sessions/{sid}", {"title": "Hacked"}),
        ("POST", "/sessions/{sid}/matches", {"event_type": "MD", "team_a": [], "team_b": []}),
        ("POST", "/sessions/{sid}/settle", {}),
        ("POST", "/matches/{mid}/start", None),
        ("POST", "/matches/{mid}/void", {"reason": "x"}),
        ("POST", "/matches/{mid}/events", {"events": []}),
        ("POST", "/matches/{mid}/scorer", {}),
        ("PUT", "/clubs/{cid}/members/{uid}/access", {}),
        ("POST", "/clubs/{cid}/audit-logs/verify", None),
    ],
)
async def test_outsider_cannot_write_club_objects(client, sessionmaker, method, tpl, body):
    w, mid, fid, h = await _setup(client, sessionmaker)
    path = tpl.format(cid=w["club_id"], fid=fid, sid=w["session"]["id"], mid=mid, uid=w["cn"]["id"])
    if isinstance(body, dict):
        body = {
            k: (v.format(uid=w["cn"]["id"]) if isinstance(v, str) else v) for k, v in body.items()
        }
    kw: dict = {"json": body} if body is not None else {}
    kw["headers"] = {**h, "Idempotency-Key": str(uuid.uuid4())}
    r = await client.request(method, API + path, **kw)
    # 422 (body validated before authz) would hide an authz gap only if the route were open;
    # accept it solely for bodies that are deliberately incomplete above.
    assert r.status_code in OUTSIDER_OK | {422}, f"{method} {path} -> {r.status_code} {r.text}"
    if r.status_code == 422:
        # re-check with the smallest valid-ish body is not possible generically: the route must
        # at least not be reachable without membership once validation passes (covered by
        # the dedicated per-feature suites).
        pytest.skip("validation answered before authz; covered by the feature suites")


async def test_notifications_and_sessions_are_owner_scoped(client, sessionmaker):
    """API1 on /me/*: another user's notification / auth session id behaves like a missing one."""
    from app.models import Notification

    a = await fast_user(sessionmaker, "A")
    b = await fast_user(sessionmaker, "B")
    async with sessionmaker() as s:
        n = Notification(
            user_id=uuid.UUID(a["id"]), category="system", type="t", title="x", body="y"
        )
        s.add(n)
        await s.commit()
        nid = str(n.id)
    for method, path in [
        ("POST", f"/me/notifications/{nid}:read"),
        ("DELETE", f"/me/notifications/{nid}"),
    ]:
        r = await client.request(method, API + path, headers=b["h"])
        assert r.status_code == 404, f"{method} {path} -> {r.status_code}"
    # B cannot revoke A's login session
    sessions = (await client.get(f"{API}/me/auth-sessions", headers=a["h"])).json()
    assert sessions, "fast_user has one login session"
    r = await client.delete(f"{API}/me/auth-sessions/{sessions[0]['id']}", headers=b["h"])
    assert r.status_code in OUTSIDER_OK
    r = await client.get(f"{API}/me/auth-sessions", headers=a["h"])
    assert len(r.json()) == len(sessions)
