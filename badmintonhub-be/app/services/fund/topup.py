"""TopupService (F08 UC-08-02): VietQR payment intents.

An intent books nothing: it only reserves a code (``SMQ7 K7P2QX``, unique forever, I-06) that
lets the reconciliation step (``reconciliation.py``) recognise the payer when the money lands in
the club's real bank account. Status changes after creation come from reconciliation, the user
(cancel) and the ``payment_intent_expire`` job.

Realtime: the app polls ``GET /payment-intents/{id}`` every 3 s; the SSE stream of UC-08-02
step 6 is not built yet (``payment_intent.updated`` events are already published).
"""

import secrets
import uuid
from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.security import decrypt_field
from app.models import Charge, Fund, PaymentIntent, User
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund_payments import (
    MAX_TOPUP,
    MIN_TOPUP,
    PaymentIntentIn,
    PaymentIntentOut,
    TopupSuggestionsOut,
    TransferInfoOut,
)
from app.services.fund.charges import ChargeService
from app.services.fund.funds import charge_out, not_linked
from app.services.fund.ledger import LedgerService, vn_today
from app.services.fund.vietqr import BANKS, bank_name, vietqr_payload
from app.services.rbac.permissions import PermissionService

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # BR-08-08: no I, O, 0, 1
CODE_LEN = 6
INTENT_TTL = timedelta(minutes=15)  # BR-08-09
MAX_PENDING = 5  # BR-08-10


def random_code() -> str:
    return "".join(secrets.choice(ALPHABET) for _ in range(CODE_LEN))


def intent_not_found() -> AppError:
    return AppError(404, "PAYMENT_INTENT_NOT_FOUND", "Không tìm thấy lệnh nạp.")


def not_pending() -> AppError:
    return AppError(409, "PAYMENT_INTENT_NOT_PENDING", "Lệnh nạp không còn ở trạng thái chờ.")


def charge_not_open(details: dict[str, str] | None = None) -> AppError:
    return AppError(
        422, "CHARGE_NOT_OPEN", "Khoản phải thu đã được trả hoặc không phải của bạn.", details
    )


def transfer_of(fund: Fund, amount: int, content: str) -> tuple[str | None, TransferInfoOut | None]:
    if not (fund.bank_linked_at and fund.bank_code in BANKS and fund.account_no_enc):
        return None, None
    assert fund.bank_code is not None
    account_no = decrypt_field(fund.account_no_enc)
    return vietqr_payload(fund.bank_code, account_no, amount, content), TransferInfoOut(
        bank_code=fund.bank_code,
        bank_name=bank_name(fund.bank_code),
        account_no=account_no,
        account_holder=fund.account_holder or "",
        amount=amount,
        content=content,
    )


def intent_out(fund: Fund, pi: PaymentIntent) -> PaymentIntentOut:
    qr, transfer = transfer_of(fund, pi.amount, pi.transfer_content)
    return PaymentIntentOut(
        id=pi.id,
        fund_id=pi.fund_id,
        user_id=pi.user_id,
        amount=pi.amount,
        code=pi.code,
        transfer_content=pi.transfer_content,
        allocations={str(k): int(v) for k, v in (pi.allocations or {}).items()},
        status=pi.status,
        expires_at=pi.expires_at,
        paid_amount=pi.paid_amount,
        paid_late=pi.paid_late,
        paid_at=pi.paid_at,
        proof_media_id=pi.proof_media_id,
        cancelled_at=pi.cancelled_at,
        created_at=pi.created_at,
        qr=qr,
        transfer=transfer,
    )


def publish_intent(db: AsyncSession, pi: PaymentIntent) -> None:
    publish(
        db,
        "payment_intent.updated",
        "payment_intent",
        pi.id,
        {
            "user_id": str(pi.user_id),
            "fund_id": str(pi.fund_id),
            "status": pi.status,
            "paid_amount": pi.paid_amount,
            "paid_late": pi.paid_late,
        },
    )


class TopupService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)

    async def _unique_code(self) -> str:
        for _ in range(8):
            c = random_code()
            if (
                await self.db.scalar(select(PaymentIntent.id).where(PaymentIntent.code == c))
                is None
            ):
                return c
        raise AppError(500, "PAYMENT_CODE_EXHAUSTED", "Không tạo được mã nạp, vui lòng thử lại.")

    async def suggestions(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> TopupSuggestionsOut:
        """UC-08-02 step 1 / A4 (a restricted member gets the total debt as the default)."""
        fund = await self.ledger.fund(fund_id)
        (await self.perms.context(fund.club_id, user_id)).require("fund.topup")
        if fund.bank_linked_at is None:
            raise not_linked()
        open_ = await self.charges.open_charges(fund.id, user_id)
        total = sum(c.outstanding for c in open_)
        today = vn_today()
        allocations: dict[str, int] = {}
        left = MAX_TOPUP
        for c in open_:
            take = min(c.outstanding, left)
            if take <= 0:
                break
            allocations[str(c.id)] = take
            left -= take
        return TopupSuggestionsOut(
            charges=[charge_out(c, today) for c in open_],
            total_debt=total,
            credit=await self.ledger.credit_of(fund.id, user_id),
            suggested_amount=min(max(total, MIN_TOPUP), MAX_TOPUP) if total else None,
            suggested_allocations=allocations,
        )

    async def create(
        self, fund_id: uuid.UUID, user: User, data: PaymentIntentIn
    ) -> PaymentIntentOut:
        fund = await self.ledger.fund(fund_id)
        # fund.topup stays allowed while restricted (BR-08-32): paying is how one gets out.
        (await self.perms.context(fund.club_id, user.id)).require("fund.topup")
        # Serialises intent creation per fund so the pending limit cannot be raced.
        fund = await self.ledger.lock(fund)
        if fund.bank_linked_at is None:
            raise not_linked()
        if not MIN_TOPUP <= data.amount <= MAX_TOPUP:
            raise AppError(
                422,
                "PAYMENT_AMOUNT_INVALID",
                "Số tiền nạp phải từ 10.000 ₫ đến 50.000.000 ₫.",
                {"min": MIN_TOPUP, "max": MAX_TOPUP},
            )
        total = 0
        for cid, amt in data.allocations.items():
            c = await self.db.get(Charge, cid)
            if (
                c is None
                or c.fund_id != fund.id
                or c.user_id != user.id
                or c.status not in OPEN_CHARGE_STATUSES
                or amt > c.outstanding
            ):
                raise charge_not_open({"id": str(cid)})
            total += amt
        if total > data.amount:
            raise charge_not_open({"reason": "allocations_exceed_amount"})
        now = utcnow()
        pending = int(
            await self.db.scalar(
                select(func.count()).where(
                    PaymentIntent.user_id == user.id,
                    PaymentIntent.status == "pending",
                    PaymentIntent.expires_at > now,
                )
            )
            or 0
        )
        if pending >= MAX_PENDING:
            raise AppError(
                429,
                "PAYMENT_INTENT_LIMIT",
                "Bạn đang có quá nhiều lệnh nạp chờ thanh toán. Hãy huỷ bớt hoặc đợi hết hạn.",
                {"max_pending": MAX_PENDING},
            )
        code = await self._unique_code()
        pi = PaymentIntent(
            fund_id=fund.id,
            user_id=user.id,
            amount=data.amount,
            code=code,
            transfer_content=f"{fund.transfer_prefix} {code}",
            allocations={str(k): int(v) for k, v in data.allocations.items()},
            status="pending",
            expires_at=now + INTENT_TTL,
            paid_late=False,
        )
        self.db.add(pi)
        await self.db.flush()
        publish_intent(self.db, pi)
        return intent_out(fund, pi)

    async def _own(
        self, intent_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> tuple[PaymentIntent, Fund]:
        stmt = select(PaymentIntent).where(PaymentIntent.id == intent_id)
        if lock:
            stmt = stmt.with_for_update()
        pi = await self.db.scalar(stmt)
        if pi is None or pi.user_id != user_id:
            raise intent_not_found()
        return pi, await self.ledger.fund(pi.fund_id)

    async def get(self, intent_id: uuid.UUID, user_id: uuid.UUID) -> PaymentIntentOut:
        pi, fund = await self._own(intent_id, user_id)
        return intent_out(fund, pi)

    async def cancel(self, intent_id: uuid.UUID, user_id: uuid.UUID) -> PaymentIntentOut:
        """UC-08-02 A1. A cancelled code still identifies the payer if money comes (A8)."""
        pi, fund = await self._own(intent_id, user_id, lock=True)
        if pi.status != "pending":
            raise not_pending()
        pi.status, pi.cancelled_at = "cancelled", utcnow()
        await self.db.flush()
        publish_intent(self.db, pi)
        return intent_out(fund, pi)

    async def proof(
        self, intent_id: uuid.UUID, user_id: uuid.UUID, media_id: uuid.UUID
    ) -> PaymentIntentOut:
        """UC-08-04 A2: "Chuyển sai nội dung? Báo Thủ quỹ". The treasurer sees it next to the
        suggested transaction. No media module yet: the upload id is stored as given."""
        pi, fund = await self._own(intent_id, user_id, lock=True)
        if pi.status in ("paid", "mismatch"):
            raise AppError(409, "PAYMENT_INTENT_ALREADY_PAID", "Lệnh nạp này đã nhận được tiền.")
        pi.proof_media_id = media_id
        await self.db.flush()
        publish(
            self.db,
            "payment_intent.proof_submitted",
            "fund",
            fund.id,
            {"intent_id": str(pi.id), "user_id": str(pi.user_id), "amount": pi.amount},
        )
        return intent_out(fund, pi)
