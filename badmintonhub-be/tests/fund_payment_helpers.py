"""Shared helpers for the fund payment tests (F08 UC-08-02/03/04/13). No tests here."""

import json
import time
import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import select

from app.core.db import utcnow
from app.models import AuditLog, BankTransaction, PaymentIntent
from app.models.infra import OutboxEvent
from app.services.fund.reconciliation import signature_of
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import ACCOUNT_NO, add_charge, link_bank, u
from tests.test_clubs_helpers import step_up
from tests.test_sessions_helpers import fast_user, idem

API = "/api/v1"
SECRET = "casso-test-secret"


async def fund_club(sm, *, balance: int = 0, provider: str | None = "casso") -> dict[str, Any]:
    """CANON cast: Minh Hoàng (chairman), Lan Ngọc (treasurer), Tuấn Kiệt, Minh Quân, Văn Đức
    (members); a T11 dues charge of 150.000 for Tuấn Kiệt."""
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    tq = await fast_user(sm, "Lan Ngọc", 1350)
    await add_to_club(sm, club_id, tq["id"], role="treasurer")
    people = {"cn": cn, "tq": tq}
    for key, name in (("tk", "Tuấn Kiệt"), ("mq", "Minh Quân"), ("vd", "Văn Đức")):
        p = await fast_user(sm, name)
        await add_to_club(sm, club_id, p["id"])
        people[key] = p
    fid = await link_bank(sm, club_id, balance=balance, provider=provider, secret=SECRET)
    t11 = await add_charge(sm, fid, people["tk"]["id"], 150_000)
    return {"club_id": club_id, "fid": fid, "t11": t11, **people}


async def create_intent(
    client, h, fid, amount: int, allocations: dict[Any, int] | None = None, key: str | None = None
):
    return await client.post(
        f"{API}/funds/{fid}/payment-intents",
        headers=idem(h, key),
        json={"amount": amount, "allocations": {str(k): v for k, v in (allocations or {}).items()}},
    )


_seq = 0


async def webhook(
    client,
    amount: int,
    content: str,
    *,
    txn_id: str | None = None,
    account_no: str = ACCOUNT_NO,
    booked_at: datetime | None = None,
    secret: str = SECRET,
    provider: str = "casso",
    ts: int | None = None,
    signature: str | None = None,
    raw: bytes | None = None,
):
    global _seq
    _seq += 1
    body = {
        "provider_txn_id": txn_id or f"casso-{uuid.uuid4().hex[:12]}-{_seq}",
        "account_no": account_no,
        "amount": amount,
        "content": content,
        "booked_at": (booked_at or utcnow()).isoformat(),
    }
    data = raw if raw is not None else json.dumps(body).encode()
    return await client.post(
        f"{API}/webhooks/bank/{provider}",
        content=data,
        headers={
            "Content-Type": "application/json",
            "X-Signature": signature or signature_of(secret, data),
            "X-Timestamp": str(ts if ts is not None else int(time.time())),
        },
    )


async def txns(sm, fid) -> list[BankTransaction]:
    async with sm() as s:
        return list(
            (
                await s.scalars(
                    select(BankTransaction)
                    .where(BankTransaction.fund_id == u(fid))
                    .order_by(BankTransaction.created_at, BankTransaction.id)
                )
            ).all()
        )


async def intent_row(sm, intent_id) -> PaymentIntent:
    async with sm() as s:
        pi = await s.get(PaymentIntent, u(intent_id))
        assert pi is not None
        return pi


async def events(sm, event_type: str) -> list[dict[str, Any]]:
    async with sm() as s:
        return [
            e.payload
            for e in (
                await s.scalars(
                    select(OutboxEvent)
                    .where(OutboxEvent.event_type == event_type)
                    .order_by(OutboxEvent.created_at)
                )
            ).all()
        ]


async def audit_actions(sm, club_id) -> list[str]:
    async with sm() as s:
        return list(
            (
                await s.scalars(
                    select(AuditLog.action)
                    .where(AuditLog.club_id == u(club_id))
                    .order_by(AuditLog.seq)
                )
            ).all()
        )


async def with_step_up(client, sms, h, purpose: str) -> dict[str, str]:
    return {**h, "X-Step-Up-Token": await step_up(client, sms, h, purpose)}
