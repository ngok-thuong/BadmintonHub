"""NFR-08-05 / ROADMAP Sprint 4: random sequences of fund operations keep the ledger sound.

Each example builds a fresh club and runs up to 25 operations through the real services
(receipts with random allocations, charges, FIFO offset, waivers, refunds, topup reversals,
session-style holds). Business errors (AppError) are allowed — they are rejections, and the
transaction is rolled back — but after every committed step ``check_invariants`` must hold:
Σ postings = 0 per entry, caches = sums, receivable = Σ open charges, credit ≥ 0."""

import uuid
from datetime import date
from types import SimpleNamespace
from typing import Any

from hypothesis import HealthCheck, given, settings
from hypothesis import strategies as st
from sqlalchemy import select

from app.core.errors import AppError
from app.models import Charge, ExpenseRequest, JournalEntry, User
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund_debt import WaiveIn
from app.schemas.fund_payments import RefundIn, ReverseIn
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.corrections import CorrectionService
from app.services.fund.ledger import LedgerService
from app.services.fund.waivers import WaiverService
from app.services.rbac.audit import AuditActor
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import check_invariants, link_bank
from tests.test_sessions_helpers import fast_user


class _StepUp:
    async def consume(self, *a: Any, **k: Any) -> Any:
        return SimpleNamespace(id=None)


AMOUNTS = st.integers(min_value=1, max_value=60).map(lambda k: k * 5_000)
OPS = st.lists(
    st.one_of(
        st.tuples(st.just("charge"), st.integers(0, 2), AMOUNTS),
        st.tuples(st.just("receive"), st.integers(0, 2), AMOUNTS, st.booleans()),
        st.tuples(st.just("waive"), st.integers(0, 2), st.integers(0, 5), st.booleans()),
        st.tuples(st.just("refund"), st.integers(0, 2), AMOUNTS),
        st.tuples(st.just("reverse"), st.integers(0, 5)),
        st.tuples(st.just("hold"), AMOUNTS),
        st.tuples(
            st.just("release"),
        ),
    ),
    min_size=1,
    max_size=25,
)


@settings(
    max_examples=25,
    deadline=None,
    suppress_health_check=[HealthCheck.function_scoped_fixture, HealthCheck.too_slow],
)
@given(ops=OPS)
async def test_random_operations_keep_ledger_balanced(sessionmaker, ops) -> None:
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    members = []
    for i in range(3):
        m = await fast_user(sessionmaker, f"Thành viên {i}")
        await add_to_club(sessionmaker, club_id, m["id"])
        members.append(uuid.UUID(m["id"]))
    fid = await link_bank(
        sessionmaker, club_id, balance=1_000_000, account_no=f"9{uuid.uuid4().int % 10**11:011d}"
    )
    chairman = uuid.UUID(cn["id"])
    hold_ids: list[uuid.UUID] = []

    for op in ops:
        async with sessionmaker() as s:
            ledger = LedgerService(s)
            charges = ChargeService(s, ledger)
            f = await ledger.fund(fid, lock=True)
            user = await s.get(User, chairman)
            actor = AuditActor(chairman)
            try:
                kind = op[0]
                if kind == "charge":
                    await charges.create(
                        f, members[op[1]], "other", "Phụ thu", op[2], date(2026, 11, 25)
                    )
                    await charges.apply_credit(f, members[op[1]])
                elif kind == "receive":
                    uid = members[op[1]]
                    alloc = {}
                    if op[3]:
                        for c in await charges.open_charges(fid, uid):
                            alloc[str(c.id)] = c.outstanding
                    await charges.receive(
                        f, uid, op[2], alloc, ref_type="test", ref_id=None, memo="nạp"
                    )
                elif kind == "waive":
                    open_ = (
                        await s.scalars(
                            select(Charge)
                            .where(
                                Charge.fund_id == fid,
                                Charge.user_id == members[op[1]],
                                Charge.status.in_(OPEN_CHARGE_STATUSES),
                            )
                            .order_by(Charge.created_at)
                        )
                    ).all()
                    if not open_:
                        continue
                    c = open_[op[2] % len(open_)]
                    amt = None if op[3] else max(1, c.outstanding // 2)
                    await WaiverService(s).waive(
                        c.id,
                        user,
                        WaiveIn(amount=amt, reason="Chấn thương nghỉ cả tháng"),
                        _StepUp(),
                        "t",
                        actor,
                    )  # type: ignore[arg-type]
                elif kind == "refund":
                    await CorrectionService(s).refund(
                        fid,
                        user,
                        RefundIn(
                            user_id=members[op[1]],
                            amount=op[2],
                            reason="Hoàn tiền",
                            receipt_media_id=uuid.uuid4(),
                        ),
                        _StepUp(),
                        "t",
                        actor,  # type: ignore[arg-type]
                    )
                elif kind == "reverse":
                    entries = (
                        await s.scalars(
                            select(JournalEntry)
                            .where(
                                JournalEntry.fund_id == fid,
                                JournalEntry.kind.in_(("topup", "refund")),
                            )
                            .order_by(JournalEntry.created_at)
                        )
                    ).all()
                    if not entries:
                        continue
                    e = entries[op[1] % len(entries)]
                    await CorrectionService(s).reverse(
                        e.id, user, ReverseIn(reason="Ghi nhầm người nộp"), _StepUp(), "t", actor
                    )  # type: ignore[arg-type]
                elif kind == "hold":
                    # A hold needs a source row (I-16): an approved expense request.
                    er = ExpenseRequest(
                        fund_id=fid,
                        title="Giữ",
                        category="other",
                        amount=op[1],
                        requested_by=chairman,
                        required_approvals=1,
                        status="approved",
                    )
                    s.add(er)
                    await s.flush()
                    await ledger.hold(f, op[1], expense_request_id=er.id, check_available=True)
                    hold_ids.append(er.id)
                elif kind == "release":
                    if not hold_ids:
                        continue
                    h = await ledger.active_hold(expense_request_id=hold_ids.pop())
                    if h is not None:
                        await ledger.close_hold(f, h, "released")
                for uid in members:
                    await StandingService(s, charges).evaluate(f, uid)
                await s.commit()
            except AppError:
                await s.rollback()
        await check_invariants(sessionmaker, fid)
