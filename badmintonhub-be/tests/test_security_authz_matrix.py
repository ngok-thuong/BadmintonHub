"""SECURITY_REVIEW O-7: function-level authz matrix generated from F04 §2.2 (app/core/
permissions.py is the code copy of that table).

``test_security_bola.py`` covers "signed-in user of no club". This suite adds the two cases the
review left open, against REAL objects of club A (so a 404 cannot hide a missing check):

(a) a member of ANOTHER club (its chairman and a plain member) calling every club-A function:
    403 ``NOT_A_MEMBER`` / ``PERMISSION_DENIED`` or 404 ``*_NOT_FOUND``;
(b) a treasurer, pro-committee member and plain member of club A calling every function whose key
    the matrix does not give their role (◐ cells whose condition the actor does not meet count as
    ✗): 403 ``PERMISSION_DENIED`` — never a 2xx, never a step-up / precondition prompt.
"""

import uuid
from dataclasses import dataclass, field
from typing import Any

from sqlalchemy import select

from app.core.permissions import ALL, BCM, CN, PERMISSIONS, TQ, TV
from app.models import JournalEntry
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import add_charge, link_bank
from tests.match_helpers import API, create_match, world
from tests.test_clubs_helpers import member_id
from tests.test_sessions_helpers import fast_user, idem

NOT_MEMBER_CODES = {"NOT_A_MEMBER", "PERMISSION_DENIED"}
# Same-club denials: the generic code, or a domain code naming the ◐ rule that failed.
DENIED_CODES = {"PERMISSION_DENIED", "NOT_SCORER", "GUARANTOR_MUST_BE_CHAIRMAN"}


@dataclass(frozen=True)
class Case:
    key: str  # permission key of F04 §2.2 the route is guarded by
    method: str
    path: str  # formatted with the ids of ``_world``
    body: Any = None
    # roles that hold the key in the matrix but fail its ◐ condition on these objects
    cond_denied: frozenset[str] = field(default_factory=frozenset)

    def denied_roles(self) -> frozenset[str]:
        return (ALL - PERMISSIONS[self.key].roles) | self.cond_denied


SCHED = [{"weekday": 3, "start_time": "19:30", "end_time": "21:30"}]
EXPENSE = {
    "title": "Mua 2 hộp cầu AS40",
    "category": "shuttle",
    "amount": 200_000,
    "payout_mode": "direct_payee",
    "beneficiary": {"name": "Shop Cầu Lông Q7", "bank_code": "VCB", "account_no": "0071003391"},
}
NOT_OWNER = frozenset({TQ, TV})  # ◐ TV "only sessions I created": the session is the chairman's
NOT_SCORER = frozenset({TQ, TV})  # ◐ match.score: only the assigned scorer (the BCM here)

CASES: list[Case] = [
    # F03 club & members
    Case("club.update", "PATCH", "/clubs/{cid}", {"name": "Hacked"}),
    Case("club.update", "PUT", "/clubs/{cid}/schedules", {"schedules": SCHED}),
    Case("members.approve", "GET", "/clubs/{cid}/join-requests"),
    Case("members.approve", "POST", "/clubs/{cid}/join-requests/{jr}:approve"),
    Case("members.approve", "POST", "/clubs/{cid}/join-requests/{jr}:reject", {}),
    Case("members.invite", "POST", "/clubs/{cid}/invitations", {"invitee_id": "{stranger}"}),
    Case("members.invite", "GET", "/clubs/{cid}/invite"),
    Case("members.invite", "POST", "/clubs/{cid}/invites", {}),
    Case("members.invite", "PATCH", "/invites/{cinv}", {"max_uses": 5}),
    Case("members.invite", "POST", "/invites/{cinv}:regenerate"),
    Case("members.invite", "DELETE", "/invites/{cinv}"),
    Case("members.remove", "POST", "/clubs/{cid}/members/{tk_mid}:remove", {"reason": "Vi phạm"}),
    Case("members.view_debt", "GET", "/funds/{fid}/debts"),
    # F04 roles & audit
    Case("roles.assign", "PUT", "/clubs/{cid}/members/{tk_mid}/access", {"role": "treasurer"}),
    Case("audit.view", "GET", "/clubs/{cid}/audit-logs"),
    Case("audit.verify", "POST", "/clubs/{cid}/audit-logs/verify", {}),
    # F05 sessions & F10 session invites
    Case("session.create", "POST", "/clubs/{cid}/sessions", "{session_body}"),
    Case("session.update", "PATCH", "/sessions/{sid}", {"title": "Hacked"}, NOT_OWNER),
    Case("session.cancel", "POST", "/sessions/{sid}/cancel", {"reason": "Hacked"}, NOT_OWNER),
    Case("session.update", "POST", "/sessions/{sid}/finish", None, NOT_OWNER),
    Case("session.invite", "POST", "/sessions/{sid}/invites", {}, NOT_OWNER),
    Case("session.roster.manage", "DELETE", "/sessions/{sid}/registrations/{reg}"),
    Case("session.checkin.manage", "POST", "/sessions/{sid}/registrations/{reg}/check-in"),
    Case("session.cost.edit", "PUT", "/sessions/{sid}/expenses", {"items": []}),
    Case("session.settle", "POST", "/sessions/{sid}/settle", {}),
    # F06 matches & Elo
    Case(
        "match.create",
        "POST",
        "/sessions/{sid}/matches",
        {"event_type": "MD", "team_a": ["{tk}", "{hn}"], "team_b": ["{mq}", "{vd}"]},
    ),
    Case("match.create", "POST", "/sessions/{sid}/pairing/suggest", {"event_type": "MD"}),
    Case("match.score", "POST", "/matches/{mid}/start", None, NOT_SCORER),
    Case("match.score", "POST", "/matches/{mid}/scorer", {"scorer_id": "{actor}"}, NOT_SCORER),
    Case("match.void", "POST", "/matches/{mid}/void", {"reason": "Huỷ kết quả"}),
    Case(
        "elo.adjust",
        "POST",
        "/clubs/{cid}/members/{tk}/rating-adjustments",
        {"delta": 10, "reason": "Biên bản giải nội bộ"},
        frozenset({BCM}),  # ◐ BCM needs scope.can_adjust_elo (default false)
    ),
    # F08 fund
    Case("fund.expense.create", "POST", "/funds/{fid}/expense-requests", EXPENSE),
    Case("fund.expense.approve", "POST", "/expense-requests/{exp}/approve", {}),
    Case("fund.expense.approve", "POST", "/expense-requests/{exp}/reject", {"reason": "Không"}),
    Case("fund.payment.confirm", "GET", "/funds/{fid}/bank-transactions"),
    Case(
        "fund.payment.confirm",
        "POST",
        "/funds/{fid}/manual-receipts",
        {"user_id": "{tk}", "amount": 150_000, "booked_at": "2026-11-20T10:00:00+07:00"},
    ),
    Case("fund.charge.remind", "POST", "/funds/{fid}/reminders", {"user_ids": ["{tk}"]}),
    Case("fund.charge.waive", "POST", "/charges/{charge}/waive", {"reason": "Miễn phí tháng"}),
    Case(
        "fund.grace.grant",
        "POST",
        "/clubs/{cid}/members/{tk_mid}/grace-periods",
        {"commit": True, "note": "Hứa trả cuối tháng"},
    ),
    Case(
        "fund.refund",
        "POST",
        "/funds/{fid}/refunds",
        {"user_id": "{tk}", "amount": 10_000, "reason": "Hoàn tiền chuyển trùng"},
    ),
    Case("fund.policy.update", "PUT", "/clubs/{cid}/finance-policy", {"grace_days": 3}),
    Case(
        "fund.account.update",
        "PUT",
        "/clubs/{cid}/fund/bank-account",
        {"bank_code": "VCB", "account_no": "0071003391", "account_holder": "HACKER"},
    ),
    Case(
        "fund.entry.reverse",
        "POST",
        "/journal-entries/{entry}/reverse",
        {"reason": "Gán nhầm người nộp tiền"},
    ),
]


def _fill(v: Any, ids: dict[str, Any]) -> Any:
    if isinstance(v, str):
        if v == "{session_body}":
            return ids["session_body"]
        return v.format(**ids) if "{" in v else v
    if isinstance(v, list):
        return [_fill(x, ids) for x in v]
    if isinstance(v, dict):
        return {k: _fill(x, ids) for k, x in v.items()}
    return v


async def _world(client, sm) -> dict[str, Any]:
    """Club A with one object of each kind + club B (its chairman and a plain member)."""
    w = await world(client, sm)
    cid, cn = w["club_id"], w["cn"]
    tq = await fast_user(sm, "Thủ Quỹ")
    await add_to_club(sm, cid, tq["id"], role="treasurer")
    tv = await fast_user(sm, "Lan Anh")  # plain member, in no match
    await add_to_club(sm, cid, tv["id"])
    fid = await link_bank(sm, cid, balance=2_000_000)
    r = await create_match(client, w)
    assert r.status_code == 201, r.text
    mid = r.json()["id"]
    tk = w["p"]["TK"]
    charge = await add_charge(sm, fid, tk["id"], 150_000)
    async with sm() as s:
        entry = await s.scalar(select(JournalEntry.id).where(JournalEntry.fund_id == fid).limit(1))
    r = await client.post(
        f"{API}/funds/{fid}/expense-requests",
        headers=idem(cn["h"]),
        json={**EXPENSE, "submit": True},
    )
    assert r.status_code == 201, r.text
    exp = r.json()["id"]
    stranger = await fast_user(sm, "Người Lạ")
    r = await client.post(f"{API}/clubs/{cid}/join-requests", headers=stranger["h"], json={})
    assert r.status_code in (200, 201), r.text
    jr = r.json()["request"]["id"]
    r = await client.post(f"{API}/clubs/{cid}/invites", headers=cn["h"], json={})
    assert r.status_code in (200, 201), r.text
    cinv = r.json()["id"]
    sid = w["session"]["id"]
    regs = (await client.get(f"{API}/sessions/{sid}/registrations", headers=cn["h"])).json()
    reg = next(x["id"] for x in regs if x["user_id"] == tk["id"])
    # club B
    b_cn = await fast_user(sm, "Chủ Nhiệm B")
    b_club = await make_club(sm, b_cn["id"], name="CLB Khác Q1")
    b_tv = await fast_user(sm, "Thành Viên B")
    await add_to_club(sm, b_club, b_tv["id"])
    sess = w["session"]
    ids = {
        "cid": cid,
        "fid": str(fid),
        "sid": sid,
        "mid": mid,
        "tk": tk["id"],
        "hn": w["p"]["HN"]["id"],
        "mq": w["p"]["MQ"]["id"],
        "vd": w["p"]["VD"]["id"],
        "tk_mid": str(await member_id(sm, cid, tk["id"])),
        "charge": str(charge),
        "entry": str(entry),
        "exp": exp,
        "jr": jr,
        "cinv": cinv,
        "reg": reg,
        "stranger": stranger["id"],
        "session_body": {
            "title": "Buổi lén",
            "venue_id": sess["venue"]["id"] if "venue" in sess else sess["venue_id"],
            "court_ids": [c["id"] for c in sess.get("courts", [])] or sess.get("court_ids"),
            "start_at": sess["start_at"],
            "end_at": sess["end_at"],
            "capacity": 8,
        },
    }
    actors = {TQ: tq, BCM: w["bcm"], TV: tv, "other_chairman": b_cn, "other_member": b_tv}
    return {"ids": ids, "actors": actors}


async def _call(client, case: Case, ids: dict[str, Any], actor: dict[str, Any]):
    ids = {**ids, "actor": actor["id"]}
    path = case.path.format(**ids)
    kw: dict[str, Any] = {"headers": {**idem(actor["h"]), "If-Match": "1"}}
    if case.body is not None:
        kw["json"] = _fill(case.body, ids)
    return path, await client.request(case.method, API + path, **kw)


def test_matrix_covers_every_admin_key():
    """Every key the matrix denies to TV (i.e. a ban-chủ-nhiệm function) that has a P0 route is
    exercised; the rest have no route yet (P1/P2 or no endpoint)."""
    covered = {c.key for c in CASES}
    admin_keys = {k for k, p in PERMISSIONS.items() if TV not in p.roles}
    no_route = {
        "club.transfer",  # P1
        "club.delete",  # P2
        "members.export",  # Pro / P1
        "roles.scope.update",  # P1
        "roles.override",  # P1
        "audit.export",  # P2
        "tournament.manage",  # P2
        "fund.expense.pay",  # needs an approved expense: covered in test_fund_expenses
        "fund.report.export",  # Pro / P1
        "booking.create",  # F07 booking: P1
        "venue.hold.manage",  # P1
        "feed.announce",  # F09: Sprint 7
        "feed.pin",
        "feed.moderate",
        "billing.manage",  # F12
    }
    assert admin_keys - covered - no_route == set()


async def _run(client, sm, who: str) -> list[str]:
    world_ = await _world(client, sm)
    ids, actor = world_["ids"], world_["actors"][who]
    problems = []
    for case in CASES:
        if who in (TQ, BCM, TV) and who not in case.denied_roles():
            continue
        path, r = await _call(client, case, ids, actor)
        code = (
            r.json().get("code")
            if r.headers.get("content-type", "").startswith("application/json") and r.content
            else None
        )
        if who in (TQ, BCM, TV):
            ok = r.status_code == 403 and code in DENIED_CODES
        else:
            ok = (r.status_code == 403 and code in NOT_MEMBER_CODES) or (
                r.status_code == 404 and str(code).endswith("NOT_FOUND")
            )
        if not ok:
            problems.append(f"{case.key}: {case.method} {path} -> {r.status_code} {code}")
    return problems


async def test_member_of_other_club_chairman(client, sessionmaker):
    problems = await _run(client, sessionmaker, "other_chairman")
    assert not problems, "\n".join(problems)


async def test_member_of_other_club_plain(client, sessionmaker):
    problems = await _run(client, sessionmaker, "other_member")
    assert not problems, "\n".join(problems)


async def test_plain_member_vs_committee_functions(client, sessionmaker):
    problems = await _run(client, sessionmaker, TV)
    assert not problems, "\n".join(problems)


async def test_treasurer_vs_other_roles_functions(client, sessionmaker):
    problems = await _run(client, sessionmaker, TQ)
    assert not problems, "\n".join(problems)


async def test_pro_committee_vs_other_roles_functions(client, sessionmaker):
    problems = await _run(client, sessionmaker, BCM)
    assert not problems, "\n".join(problems)


def test_denied_sets_follow_the_matrix():
    """Spot-check the generator against F04 §2.2 rows."""
    by = {(c.key, c.method, c.path): c.denied_roles() for c in CASES}
    assert by[("members.approve", "GET", "/clubs/{cid}/join-requests")] == {BCM, TV}
    assert by[("session.settle", "POST", "/sessions/{sid}/settle")] == {BCM, TV}
    assert by[("match.create", "POST", "/sessions/{sid}/pairing/suggest")] == {TQ, TV}
    assert by[("roles.assign", "PUT", "/clubs/{cid}/members/{tk_mid}/access")] == {TQ, BCM, TV}
    assert all(CN not in d for d in by.values())


async def _drop_member(sm, club_id, user_id, status: str = "left") -> None:
    from app.models import ClubMember

    async with sm() as s:
        m = await s.scalar(
            select(ClubMember).where(
                ClubMember.club_id == uuid.UUID(club_id), ClubMember.user_id == uuid.UUID(user_id)
            )
        )
        assert m is not None
        m.status = status
        await s.commit()


async def test_former_member_loses_the_scorer_role(client, sessionmaker):
    """Bug found by this matrix: ``matches.scorer_id == me`` alone used to be enough to start,
    score, hand over and void a match, even after the scorer had left or been banned from the
    club (F04 §2.2: match.score ◐ needs an active member)."""
    from tests.match_helpers import live_match

    w = await world(client, sessionmaker)
    tk = w["p"]["TK"]
    # (1) scheduled match, its scorer leaves before starting it
    r = await create_match(client, w, scorer_id=tk["id"])
    assert r.status_code == 201, r.text
    scheduled = r.json()["id"]
    # (2) live match scored by MQ, who is then banned
    m, sc = await live_match(
        client, w, scorer="MQ", a=("MQ", "HN"), b=("VD", "TK"), court_label="Sân 4"
    )
    await _drop_member(sessionmaker, w["club_id"], tk["id"])
    await _drop_member(sessionmaker, w["club_id"], w["p"]["MQ"]["id"], "banned")
    r = await client.post(f"{API}/matches/{scheduled}/start", headers=tk["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER", r.text
    mq = w["p"]["MQ"]["h"]
    r = await sc.send([sc.ev("point", "A")], h=mq)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER", r.text
    r = await client.post(f"{API}/matches/{m['id']}/scorer", headers=mq, json={})
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER", r.text
    r = await client.post(f"{API}/matches/{m['id']}/void", headers=mq, json={"reason": "Huỷ"})
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER", r.text
    # an active admin still can take the lock over
    r = await client.post(f"{API}/matches/{m['id']}/scorer", headers=w["bcm"]["h"], json={})
    assert r.status_code == 200, r.text
