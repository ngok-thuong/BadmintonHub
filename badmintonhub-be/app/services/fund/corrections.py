"""CorrectionService (F08 UC-08-13, BR-08-05/06): refunds and reversals.

Refund (T8b): the treasurer has already sent the money back from the club account; the app
records it against the member's prepaid credit, with the transfer receipt. The receipt is kept
on a ``bank_transactions`` row (``provider='manual'``, direction ``out``) that the journal entry
refers to, like every other bank movement, so the ledger shows "có biên lai".

Reversal: the mirror entry (``LedgerService.post_reversal``) plus whatever keeps the rest of
the module consistent with the ledger — charges re-opened, intent and bank transaction
returned to the reconciliation queue (T10), expense back to ``approved`` with a fresh hold.
"""

import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import (
    BankTransaction,
    ExpenseRequest,
    Fund,
    JournalEntry,
    LedgerAccount,
    PaymentIntent,
    User,
)
from app.schemas.fund_payments import RefundIn, RefundOut, ReverseIn, ReverseOut
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.ledger import LedgerService, Line, vn_today
from app.services.fund.topup import publish_intent
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService
from app.services.rbac.step_up import StepUpService

NOT_REVERSIBLE_KINDS = frozenset(
    {
        "reversal",
        "dues_charge",
        "session_charge",
        "credit_apply",
        "waiver",
        "guarantee_transfer",
        "write_off",
    }
)
ADJUSTMENT_TITLE = "Điều chỉnh đảo bút toán"


def not_reversible(reason: str) -> AppError:
    return AppError(
        409,
        "ENTRY_NOT_REVERSIBLE",
        "Không thể đảo bút toán này. Hãy ghi một bút toán mới để điều chỉnh.",
        {"reason": reason},
    )


class CorrectionService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    # ================================================================ refund
    async def refund(
        self,
        fund_id: uuid.UUID,
        user: User,
        data: RefundIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> RefundOut:
        fund = await self.ledger.fund(fund_id)
        (await self.perms.context(fund.club_id, user.id)).require("fund.refund")
        ch = await step_up.consume(user, "fund.refund", step_up_token, data.model_dump(mode="json"))
        actor.auth_method, actor.step_up_id = "otp", ch.id
        if data.receipt_media_id is None:
            raise AppError(
                422,
                "REFUND_RECEIPT_REQUIRED",
                "Cần ảnh biên lai chuyển trả để ghi nhận hoàn tiền.",
            )
        fund = await self.ledger.lock(fund)
        credit = await self.ledger.credit_of(fund.id, data.user_id)
        if data.amount > credit:
            raise AppError(
                422,
                "REFUND_EXCEEDS_CREDIT",
                "Số tiền hoàn vượt quá tiền trả trước của thành viên trong quỹ.",
                {"credit": credit, "amount": data.amount},
            )
        now = utcnow()
        txn = BankTransaction(
            fund_id=fund.id,
            provider="manual",
            provider_txn_id=f"refund:{uuid.uuid4()}",
            amount=-data.amount,
            direction="out",
            content=data.reason[:500],
            booked_at=now,
            match_status="manual",
            processed_at=now,
            attempts=0,
            flags=["refund"],
            user_id=data.user_id,
            assigned_by=user.id,
            note=data.reason,
            proof_media_id=data.receipt_media_id,
        )
        self.db.add(txn)
        await self.db.flush()
        entry = await self.ledger.post(
            fund,
            "refund",
            [
                (await self.ledger.credit(fund.id, data.user_id), data.amount),
                (await self.ledger.bank(fund.id), -data.amount),
            ],
            ref_type="bank_transaction",
            ref_id=txn.id,
            memo=f"Hoàn tiền · {data.reason}",
            actor_id=user.id,
        )
        txn.entry_id = entry.id
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.refund",
            "journal_entry",
            entry.id,
            {"credit": credit},
            {
                "user_id": data.user_id,
                "amount": data.amount,
                "reason": data.reason,
                "receipt_media_id": data.receipt_media_id,
                "bank_transaction_id": txn.id,
            },
        )
        publish(
            self.db,
            "fund.refund_recorded",
            "fund",
            fund.id,
            {"user_id": str(data.user_id), "amount": data.amount, "entry_id": str(entry.id)},
        )
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return RefundOut(
            entry_id=entry.id,
            user_id=data.user_id,
            amount=data.amount,
            credit_left=credit - data.amount,
            balance=fund.balance_cache,
        )

    # ================================================================ reversal
    async def reverse(
        self,
        entry_id: uuid.UUID,
        user: User,
        data: ReverseIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ReverseOut:
        entry = await self.db.get(JournalEntry, entry_id)
        if entry is None:
            raise AppError(404, "NOT_FOUND", "Không tìm thấy bút toán.")
        fund = await self.ledger.fund(entry.fund_id)
        (await self.perms.context(fund.club_id, user.id)).require("fund.entry.reverse")
        ch = await step_up.consume(
            user, "fund.entry.reverse", step_up_token, data.model_dump(mode="json")
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        fund = await self.ledger.lock(fund)
        if await self.db.scalar(
            select(JournalEntry.id).where(JournalEntry.reverses_id == entry.id)
        ):
            raise AppError(409, "ENTRY_ALREADY_REVERSED", "Bút toán này đã được đảo.")
        if entry.kind in NOT_REVERSIBLE_KINDS:
            raise not_reversible(entry.kind)
        if entry.kind == "expense_payout" and entry.ref_type != "expense_request":
            raise not_reversible("session_payout")  # settled sessions are corrected otherwise
        lines = await self.ledger.lines_of(entry.id)
        touches_receivable = any(a.type == "member_receivable" for a, _ in lines)
        if entry.kind != "topup" and touches_receivable:
            raise not_reversible("receivable")  # e.g. an "other" charge: waive it instead
        memo = f"Đảo bút toán · {data.reason}"
        out = ReverseOut(
            entry_id=entry.id, reverses_id=entry.id, kind=entry.kind, balance=0, details={}
        )
        member: uuid.UUID | None = None
        if entry.kind == "topup":
            member, rev = await self._reverse_topup(fund, entry, lines, user, memo, out)
        else:
            rev = await self.ledger.post_reversal(fund, entry, actor_id=user.id, memo=memo)
            if entry.kind == "refund":
                member = next((a.user_id for a, _ in lines if a.user_id), None)
            elif entry.kind == "opening_balance":
                fund.opening_balance_at = None  # can be entered again (T13)
            elif entry.kind == "expense_payout":
                await self._reopen_expense(fund, entry, out)
        if entry.ref_type == "bank_transaction" and entry.ref_id is not None:
            await self._release_txn(entry, out, back_to_queue=entry.kind in ("topup", "adjust"))
        if member is not None:
            # Credit that came back (refund mirror, re-opened charges) offsets FIFO (BR-08-12).
            await self.charges.apply_credit(fund, member, actor_id=user.id)
            await self.standing.evaluate(fund, member)
        await self.db.flush()
        await self.ledger.refresh(fund)
        out.entry_id, out.balance = rev.id, fund.balance_cache
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.entry.reverse",
            "journal_entry",
            entry.id,
            {"kind": entry.kind, "memo": entry.memo, "allocations": entry.allocations},
            {
                "reversal_id": rev.id,
                "reason": data.reason,
                "reopened": out.reopened,
                "adjustment_charge_id": out.adjustment_charge_id,
            },
        )
        publish(
            self.db,
            "fund.entry_reversed",
            "fund",
            fund.id,
            {"entry_id": str(entry.id), "reversal_id": str(rev.id), "kind": entry.kind},
        )
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return out

    async def _reverse_topup(
        self,
        fund: Fund,
        entry: JournalEntry,
        lines: list[tuple[LedgerAccount, int]],
        user: User,
        memo: str,
        out: ReverseOut,
    ) -> tuple[uuid.UUID, JournalEntry]:
        """BR-08-06. Original: Dr bank A / Cr receivable P / Cr credit C (A = P + C).
        The charges it paid are re-opened; its prepaid part comes back out of the member's
        credit only as far as that credit still exists. What FIFO already spent (and any paid
        amount that can no longer be re-opened) becomes an "other" charge, so the member's
        receivable keeps equal to the sum of open charges."""
        member = next(a.user_id for a, _ in lines if a.user_id is not None)
        paid = -sum(v for a, v in lines if a.type == "member_receivable")
        prepaid = -sum(v for a, v in lines if a.type == "member_credit")
        reopened = await self.charges.unpay(
            fund.id, {k: int(v) for k, v in (entry.allocations or {}).items()}
        )
        out.reopened = reopened
        credit_now = await self.ledger.credit_of(fund.id, member)
        spent = max(prepaid - credit_now, 0)
        gap = paid - sum(reopened.values())
        extra: list[Line] = []
        if spent:
            extra = [
                (await self.ledger.credit(fund.id, member), -spent),
                (await self.ledger.receivable(fund.id, member), spent),
            ]
        if spent + gap > 0:
            adj = await self.charges.create(
                fund,
                member,
                "other",
                ADJUSTMENT_TITLE,
                spent + gap,
                vn_today(),
                actor_id=user.id,
                post=False,
            )
            out.adjustment_charge_id = adj.id
        out.details = {"paid": paid, "prepaid": prepaid, "credit_spent": spent}
        rev = await self.ledger.post_reversal(fund, entry, actor_id=user.id, memo=memo, extra=extra)
        return member, rev

    async def _release_txn(
        self, entry: JournalEntry, out: ReverseOut, *, back_to_queue: bool
    ) -> None:
        """T10: the bank movement goes back to the queue so it can be given to the right
        person; its intent goes back to ``expired`` (§5.1, BR-08-06)."""
        txn = await self.db.scalar(
            select(BankTransaction).where(BankTransaction.id == entry.ref_id).with_for_update()
        )
        if txn is None:
            return
        out.bank_transaction_id = txn.id
        txn.flags = list(dict.fromkeys([*(txn.flags or []), "reversed"]))
        if not back_to_queue:
            await self.db.flush()
            return
        txn.match_status, txn.user_id, txn.entry_id = "unmatched", None, None
        pi = await self.db.scalar(
            select(PaymentIntent)
            .where(
                PaymentIntent.bank_transaction_id == txn.id,
                PaymentIntent.status.in_(("paid", "mismatch")),
            )
            .with_for_update()
        )
        if pi is not None:
            pi.status, pi.paid_amount, pi.paid_at = "expired", None, None
            pi.paid_late, pi.bank_transaction_id = False, None
            out.payment_intent_id = pi.id
            publish_intent(self.db, pi)
        await self.db.flush()
        publish(
            self.db,
            "fund.txn_unmatched",
            "fund",
            txn.fund_id,
            {
                "bank_transaction_id": str(txn.id),
                "amount": txn.amount,
                "direction": txn.direction,
                "reason": "reversed",
            },
        )

    async def _reopen_expense(self, fund: Fund, entry: JournalEntry, out: ReverseOut) -> None:
        req = await self.db.scalar(
            select(ExpenseRequest).where(ExpenseRequest.id == entry.ref_id).with_for_update()
        )
        if req is None:
            return
        req.status, req.paid_at, req.paid_by, req.paid_entry_id = "approved", None, None, None
        await self.db.flush()
        hold = await self.ledger.hold(
            fund,
            req.amount,
            expense_request_id=req.id,
            reason="expense",
            check_available=False,
        )
        out.details = {"expense_request_id": str(req.id), "hold_id": str(hold.id)}
        publish(
            self.db,
            "expense.updated",
            "expense_request",
            req.id,
            {"status": "approved", "reason": "payout_reversed"},
        )
