"""Creates load-test fixtures and writes them to ``loadtest/fixtures.json`` (ignored by VCS).

Run from ``badmintonhub-be/`` against the dev stack (DATABASE_URL / REDIS_URL / JWT_SECRET as for
the API; it writes straight to Postgres, so point it at a THROWAWAY database, never production)::

    uv run python -m loadtest.setup_fixtures --users 40 --matches 8

Creates ``--users`` onboarded players (email + password login, ``LOAD_PASSWORD``), one club with
a fund (all of them members), one ongoing session with everybody checked in, and ``--matches``
doubles matches in state ``live`` (4 players each, own court label, own scorer device) so each
scoring VU owns a match and its ``seq`` counter. Tokens are minted for the scorers with the
configured access-token lifetime (15 min by default): re-run the script for longer campaigns.
"""

import argparse
import asyncio
import json
import secrets
import uuid
from datetime import timedelta
from pathlib import Path
from typing import Any

import httpx
from sqlalchemy import select, update

from app.core import security
from app.core.db import SessionLocal, utcnow
from app.core.security import encrypt_field
from app.models import (
    AuthSession,
    Club,
    ClubFinancePolicy,
    Court,
    Device,
    Notification,
    PlayerProfile,
    Session,
    SessionRegistration,
    User,
    UserIdentity,
)
from app.services.clubs.membership import MembershipService
from app.services.fund.bootstrap import create_fund
from app.services.fund.funds import account_hash, mask
from app.services.identity.password import hash_password
from app.services.profile.service import ProfileService, default_display_name
from app.services.rating.service import RatingService
from app.services.rbac.audit import SYSTEM, AuditActor

NOTIFICATIONS_PER_USER = 60
LOAD_PASSWORD = "LoadTest@2026"
EMAIL_DOMAIN = "loadtest.local"
TAN_PHONG = uuid.UUID("0193a000-0000-7000-8000-000000000001")
OUT = Path(__file__).with_name("fixtures.json")


def _ok(r: httpx.Response) -> None:
    if r.is_error:
        raise SystemExit(f"{r.request.method} {r.request.url} -> {r.status_code} {r.text}")


async def _user(i: int, pw_hash: str, run: str) -> User:
    name = f"Load User {i:03d}"
    async with SessionLocal() as s:
        u = User(phone_e164=f"+8490{secrets.randbelow(10**7):07d}", full_name=name, status="active")
        s.add(u)
        await s.flush()
        email = f"load{run}{i:03d}@{EMAIL_DOMAIN}"
        u.password_hash, u.email, u.email_verified_at = pw_hash, email, utcnow()
        s.add(
            UserIdentity(
                user_id=u.id,
                provider="email",
                provider_uid=email,
                provider_email=email,
                email_verified=True,
            )
        )
        await ProfileService(s).init_user(u.id, name)
        p = await s.get(PlayerProfile, u.id)
        assert p is not None
        p.display_name = default_display_name(name)
        p.onboarded_at = utcnow()
        p.gender = "male"  # MD line-ups need men
        await RatingService(s).init_rating(u.id, 1200 + (i * 7) % 400)
        await s.commit()
        return u


async def _token(user_id: uuid.UUID, *, device: bool) -> str:
    async with SessionLocal() as s:
        dev_id = None
        if device:
            d = Device(user_id=user_id, installation_id=uuid.uuid4(), platform="android")
            s.add(d)
            await s.flush()
            dev_id = d.id
        a = AuthSession(
            user_id=user_id,
            refresh_token_hash=secrets.token_hex(32),
            expires_at=utcnow() + timedelta(days=1),
            device_id=dev_id,
        )
        s.add(a)
        await s.commit()
        return security.create_access_token(user_id, a.id)[0]


async def main(n_users: int, n_matches: int, api: str) -> None:
    run = secrets.token_hex(2)
    pw_hash = await hash_password(LOAD_PASSWORD)
    users = [await _user(i, pw_hash, run) for i in range(n_users)]
    chair = users[0]

    async with SessionLocal() as s:
        club = Club(
            name=f"Load Club {run}",
            slug=f"load-club-{run}",
            monogram="LC",
            join_mode="approval",
            listed=False,
            created_by=chair.id,
        )
        s.add(club)
        await s.flush()
        s.add(ClubFinancePolicy(club_id=club.id))
        fund = await create_fund(s, club)
        svc = MembershipService(s)
        await svc.add_member(
            club, chair.id, AuditActor(chair.id), role="chairman", audit_action="club.create"
        )
        for u in users[1:]:
            await svc.add_member(club, u.id, SYSTEM, role="member")
        # Link a bank account straight in the DB (the API flow needs an OTP step-up) so
        # payment intents (fund top-up) work; plus a notification backlog per user.
        acct = f"1088{int(run, 16):08d}"  # unique per run (uq_funds_account_no_hash)
        fund.bank_code, fund.account_holder, fund.transfer_prefix = "ICB", "CLB LOAD", "LOAD"
        fund.account_no_enc, fund.account_no_hash = (
            encrypt_field(acct),
            account_hash(acct),
        )
        fund.account_masked, fund.bank_linked_at = mask(acct), utcnow()
        for u in users:
            for n in range(NOTIFICATIONS_PER_USER):
                s.add(
                    Notification(
                        user_id=u.id,
                        category=("session", "fund", "club", "match")[n % 4],
                        type="load.test",
                        title=f"Thông báo thử tải {n}",
                        body="Nội dung thông báo dùng cho load test.",
                        club_id=club.id,
                        created_at=utcnow() - timedelta(minutes=n),
                    )
                )
        await s.commit()
        club_id, fund_id = club.id, fund.id
        courts = [
            str(c)
            for c in (
                await s.scalars(select(Court.id).where(Court.venue_id == TAN_PHONG).limit(2))
            ).all()
        ]

    chair_h = {"Authorization": f"Bearer {await _token(chair.id, device=True)}"}
    start = utcnow() + timedelta(hours=8)
    async with httpx.AsyncClient(base_url=api, timeout=30) as http:
        r = await http.post(
            f"/api/v1/clubs/{club_id}/sessions",
            headers=chair_h,
            json={
                "title": "Load session",
                "venue_id": str(TAN_PHONG),
                "court_ids": courts,
                "start_at": start.isoformat(),
                "end_at": (start + timedelta(hours=2)).isoformat(),
                "capacity": 24,
            },
        )
        _ok(r)
        session_id = uuid.UUID(r.json()["id"])
        now = utcnow()
        async with SessionLocal() as s:
            await s.execute(
                update(Session)
                .where(Session.id == session_id)
                .values(
                    start_at=now - timedelta(minutes=10),
                    end_at=now + timedelta(hours=2),
                    registration_closes_at=now - timedelta(hours=1),
                    status="ongoing",
                )
            )
            for slot, u in enumerate(users, start=1):
                s.add(
                    SessionRegistration(
                        session_id=session_id,
                        user_id=u.id,
                        status="checked_in",
                        slot_no=slot,
                        checked_in_at=utcnow(),
                        check_in_method="manual",
                    )
                )
            await s.commit()

        matches: list[dict[str, Any]] = []
        for k in range(n_matches):
            four = users[1 + 4 * k : 5 + 4 * k]
            if len(four) < 4:
                break
            scorer = four[0]
            h = {"Authorization": f"Bearer {await _token(scorer.id, device=True)}"}
            # the chairman creates the match (permission), the scorer takes the lock
            r = await http.post(
                f"/api/v1/sessions/{session_id}/matches",
                headers=chair_h,
                json={
                    "event_type": "MD",
                    "team_a": [str(u.id) for u in four[:2]],
                    "team_b": [str(u.id) for u in four[2:]],
                    "court_label": f"LT-{run}-{k}",
                    "is_ranked": False,
                    "scorer_id": str(scorer.id),
                },
            )
            _ok(r)
            mid = r.json()["id"]
            r = await http.post(f"/api/v1/matches/{mid}/start", headers=h)
            _ok(r)
            matches.append({"match_id": mid, "token": h["Authorization"].split()[1]})

    out = {
        "api": api,
        "password": LOAD_PASSWORD,
        "emails": [f"load{run}{i:03d}@{EMAIL_DOMAIN}" for i in range(n_users)],
        "club_id": str(club_id),
        "fund_id": str(fund_id),
        "session_id": str(session_id),
        "chair_token": chair_h["Authorization"].split()[1],
        "matches": matches,
    }
    OUT.write_text(json.dumps(out, indent=1))
    print(f"fixtures -> {OUT}: {n_users} users, {len(matches)} live matches, fund {fund_id}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--users", type=int, default=40)
    ap.add_argument("--matches", type=int, default=8)
    ap.add_argument("--api", default="http://127.0.0.1:8010")
    a = ap.parse_args()
    asyncio.run(main(a.users, a.matches, a.api))
