"""ReconciliationService (F08 UC-08-03, UC-08-04): bank webhook → match → book.

Flow: ``ingest`` verifies the webhook (HMAC over the raw body, timestamp, IP allowlist,
BR-08-14) and inserts ``bank_transactions`` once per ``provider_txn_id`` (I-07); the router
commits, then ``process`` matches the content against the fund's payment intents and books the
money through ``ChargeService.receive`` in a fresh transaction under the fund lock (BR-08-16).
If processing fails, ``processed_at`` stays NULL and the ``bank_reconcile_retry`` job picks
the row up again; the webhook never answers 5xx once the row is stored.

Cases (UC-08-03 table): A1/A2 wrong amount → ``mismatch``; A3 late → ``paid`` + ``paid_late``;
A4 no / unknown code → ``unmatched`` (nothing booked, BR-08-15); A5 second payment of a paid
intent → prepaid credit + flag ``duplicate``; A6 two codes → ``unmatched`` + ``ambiguous``;
A7 money out → ``unmatched`` (never auto-booked); A8 cancelled intent → credit +
``cancelled_paid``. EC-01: a well-formed but unknown code is retried a few times before it goes
to the queue; EC-02: same amount + content within 60 s → flag ``suspected_duplicate``.

Manual side (UC-08-04): treasurer queue, ``assign`` (member or "Thu khác"), ``ignore`` and
``manual_receipt`` — all step-up (BR-08-18) and audited.
"""

import hashlib
import hmac
import json
import re
import time
import unicodedata
import uuid
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any

import structlog
from pydantic import ValidationError
from sqlalchemy import and_, or_, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import new_id, utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import BankTransaction, Charge, ClubMember, Fund, PaymentIntent, User
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund_payments import (
    AssignIn,
    BankTransactionOut,
    BankWebhookIn,
    IgnoreIn,
    IntentSuggestionOut,
    ManualReceiptIn,
    ReceiptOut,
)
from app.services.fund.charges import ChargeService, Receipt, StandingService
from app.services.fund.funds import account_hash, names_of, not_linked, webhook_secrets
from app.services.fund.ledger import LedgerService
from app.services.fund.topup import publish_intent
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService
from app.services.rbac.step_up import StepUpService
from app.services.sessions.rules import VN_TZ

log = structlog.get_logger("fund.webhook")

TIMESTAMP_SKEW_S = 300  # BR-08-14
SOFT_DUPLICATE_WINDOW = timedelta(seconds=60)  # EC-02
SUGGESTION_WINDOW = timedelta(hours=24)  # UC-08-04 step 1
UNKNOWN_CODE_RETRIES = 3  # EC-01: intent may not be committed yet
CODE_CHARS = "A-HJ-NP-Z2-9"  # BR-08-08 alphabet (no I, O, 0, 1)


def normalize_content(content: str) -> str:
    """Upper-case, strip Vietnamese diacritics (incl. Đ), drop everything not A-Z / 0-9."""
    s = (content or "").replace("Đ", "D").replace("đ", "d")
    s = "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))
    return re.sub(r"[^A-Z0-9]", "", s.upper())


def find_codes(prefix: str, content: str) -> list[str]:
    """Candidate codes after ``prefix`` (overlapping, so ``SMQ7SMQ7K7P2QX`` still works)."""
    pattern = re.compile(rf"(?=({re.escape(prefix)}([{CODE_CHARS}]{{6}})))")
    out: list[str] = []
    for m in pattern.finditer(normalize_content(content)):
        if m.group(2) not in out:
            out.append(m.group(2))
    return out


def dedup(flags: list[str]) -> list[str]:
    return list(dict.fromkeys(flags))


def signature_of(secret: str, raw: bytes) -> str:
    return "sha256=" + hmac.new(secret.encode(), raw, hashlib.sha256).hexdigest()


def _signature_invalid() -> AppError:
    return AppError(401, "WEBHOOK_SIGNATURE_INVALID", "Chữ ký webhook không hợp lệ.")


def txn_not_found() -> AppError:
    return AppError(404, "BANK_TXN_NOT_FOUND", "Không tìm thấy giao dịch ngân hàng.")


def already_matched() -> AppError:
    return AppError(
        409, "BANK_TXN_ALREADY_MATCHED", "Giao dịch này đã được đối soát hoặc xử lý trước đó."
    )


def self_confirm() -> AppError:
    return AppError(
        403,
        "SELF_CONFIRM_FORBIDDEN",
        "Bạn không thể tự xác nhận khoản thu của chính mình. Hãy nhờ người có quyền khác.",
    )


def _aware(dt: datetime) -> datetime:
    # Providers in Vietnam send local wall-clock time without an offset.
    return dt.replace(tzinfo=VN_TZ) if dt.tzinfo is None else dt


@dataclass
class Ingested:
    txn_id: uuid.UUID | None
    duplicate: bool


class ReconciliationService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    # ================================================================ webhook
    async def ingest(
        self,
        provider: str,
        raw: bytes,
        signature: str | None,
        timestamp: str | None,
        client_ip: str | None,
        *,
        now: float | None = None,
    ) -> Ingested:
        allow = settings.bank_webhook_ip_allowlist
        if allow and client_ip not in allow:
            log.warning("bank_webhook_rejected", provider=provider, reason="ip", ip=client_ip)
            raise _signature_invalid()
        try:
            body = BankWebhookIn.model_validate_json(raw)
        except ValidationError as e:
            raise AppError(
                400,
                "WEBHOOK_PAYLOAD_INVALID",
                "Dữ liệu webhook không đúng định dạng.",
                {"errors": [err["loc"] for err in e.errors()][:10]},
            ) from None
        fund = await self.db.scalar(
            select(Fund).where(Fund.account_no_hash == account_hash(body.account_no))
        )
        if (
            fund is None
            or fund.webhook_provider != provider
            or not fund.webhook_secret_enc
            or not signature
        ):
            log.warning("bank_webhook_rejected", provider=provider, reason="fund", ip=client_ip)
            raise _signature_invalid()
        got = signature.strip().encode()
        # BR-08-14: during a rotation either secret signs; compare against all (no early exit).
        matches = [
            hmac.compare_digest(signature_of(secret, raw).encode(), got)
            for secret in webhook_secrets(fund)
        ]
        if not any(matches):
            log.warning(
                "bank_webhook_rejected", provider=provider, reason="signature", ip=client_ip
            )
            raise _signature_invalid()
        try:
            ts = int(timestamp or "")
        except ValueError:
            ts = 0
        if abs((now if now is not None else time.time()) - ts) > TIMESTAMP_SKEW_S:
            log.warning("bank_webhook_rejected", provider=provider, reason="skew", ip=client_ip)
            raise AppError(
                401, "WEBHOOK_TIMESTAMP_SKEW", "Thời điểm gửi webhook lệch quá 300 giây."
            )
        try:
            raw_json: Any = json.loads(raw)
        except ValueError:  # pragma: no cover - already validated above
            raw_json = None
        txn_id = await self.db.scalar(
            insert(BankTransaction)
            .values(
                id=new_id(),
                fund_id=fund.id,
                provider=provider,
                provider_txn_id=body.provider_txn_id,
                amount=body.amount,
                direction="in" if body.amount > 0 else "out",
                content=body.content[:500],
                booked_at=_aware(body.booked_at),
                match_status="unmatched",
                raw=raw_json,
                attempts=0,
                flags=[],
            )
            .on_conflict_do_nothing(index_elements=["provider_txn_id"])
            .returning(BankTransaction.id)
        )
        if txn_id is None:
            return Ingested(None, True)
        return Ingested(txn_id, False)

    # ================================================================ matching
    async def _soft_duplicate(self, txn: BankTransaction) -> bool:
        """EC-02: the bank resent the same movement under another id."""
        other = await self.db.scalar(
            select(BankTransaction.id)
            .where(
                BankTransaction.fund_id == txn.fund_id,
                BankTransaction.id != txn.id,
                BankTransaction.amount == txn.amount,
                BankTransaction.content == txn.content,
                BankTransaction.provider != "manual",
                BankTransaction.booked_at > txn.booked_at - SOFT_DUPLICATE_WINDOW,
                BankTransaction.booked_at < txn.booked_at + SOFT_DUPLICATE_WINDOW,
            )
            .limit(1)
        )
        return other is not None

    async def process(self, txn_id: uuid.UUID) -> str:
        """Matches and books one stored transaction. Idempotent: a processed row is skipped.
        Returns the outcome (``matched``, ``mismatch``, ``duplicate``, ``cancelled_paid``,
        ``unmatched``, ``ambiguous``, ``money_out``, ``deferred``, ``skipped``)."""
        fund_id = await self.db.scalar(
            select(BankTransaction.fund_id).where(BankTransaction.id == txn_id)
        )
        if fund_id is None:
            return "skipped"
        fund = await self.ledger.fund(fund_id, lock=True)
        txn = await self.db.scalar(
            select(BankTransaction)
            .where(BankTransaction.id == txn_id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        if txn is None or txn.processed_at is not None:
            return "skipped"
        now = utcnow()
        flags = list(txn.flags or [])
        if await self._soft_duplicate(txn):
            flags.append("suspected_duplicate")

        def finish_unmatched(flag: str | None, outcome: str) -> str:
            if flag:
                flags.append(flag)
            txn.flags, txn.match_status, txn.processed_at = dedup(flags), "unmatched", now
            fund.last_reconciled_at = now
            publish(
                self.db,
                "fund.txn_unmatched",
                "fund",
                fund.id,
                {
                    "bank_transaction_id": str(txn.id),
                    "amount": txn.amount,
                    "direction": txn.direction,
                    "reason": outcome,
                },
            )
            return outcome

        if txn.direction == "out":  # A7: suggest an expense later, never auto-post
            return finish_unmatched(None, "money_out")
        candidates = find_codes(fund.transfer_prefix, txn.content)
        intents = (
            list(
                (
                    await self.db.scalars(
                        select(PaymentIntent)
                        .where(PaymentIntent.fund_id == fund.id, PaymentIntent.code.in_(candidates))
                        .with_for_update()
                    )
                ).all()
            )
            if candidates
            else []
        )
        if not intents:
            if candidates and txn.attempts < UNKNOWN_CODE_RETRIES:
                txn.flags = dedup(flags)
                return "deferred"  # EC-01: retried by bank_reconcile_retry
            return finish_unmatched("no_code", "unmatched")
        if len(intents) > 1:  # A6
            return finish_unmatched("ambiguous", "ambiguous")
        pi = intents[0]
        if pi.status in ("pending", "expired"):
            outcome = "matched" if txn.amount == pi.amount else "mismatch"
            allocations = {str(k): int(v) for k, v in (pi.allocations or {}).items()}
        elif pi.status == "cancelled":  # A8
            outcome, allocations = "cancelled_paid", {}
            flags.append("cancelled_paid")
        else:  # A5: paid / mismatch already
            outcome, allocations = "duplicate", {}
            flags.append("duplicate")
        rec = await self.charges.receive(
            fund,
            pi.user_id,
            txn.amount,
            allocations,
            ref_type="bank_transaction",
            ref_id=txn.id,
            memo=pi.transfer_content,
            occurred_at=txn.booked_at,
        )
        if outcome in ("matched", "mismatch"):
            pi.paid_late = pi.status == "expired" or txn.booked_at > pi.expires_at
            pi.status = "paid" if outcome == "matched" else "mismatch"
            pi.paid_amount, pi.paid_at, pi.bank_transaction_id = txn.amount, now, txn.id
            if pi.paid_late:
                flags.append("late")
            publish_intent(self.db, pi)
        txn.flags, txn.match_status, txn.processed_at = dedup(flags), "matched", now
        txn.user_id, txn.entry_id = pi.user_id, rec.entry_id
        fund.last_reconciled_at = now
        await self.db.flush()
        await self.standing.evaluate(fund, pi.user_id)
        payload = {
            "bank_transaction_id": str(txn.id),
            "intent_id": str(pi.id),
            "user_id": str(pi.user_id),
            "amount": txn.amount,
            "intent_amount": pi.amount,
            "transfer_content": pi.transfer_content,
            "applied": rec.applied,
            "to_credit": rec.to_credit,
            "late": "late" in flags,
        }
        event = {
            "matched": "fund.topup_matched",
            "cancelled_paid": "fund.topup_matched",
            "mismatch": "fund.topup_mismatch",
            "duplicate": "fund.topup_duplicate",
        }[outcome]
        if outcome == "mismatch":
            payload["shortfall"] = max(pi.amount - txn.amount, 0)
            payload["excess"] = max(txn.amount - pi.amount, 0)
        if outcome == "cancelled_paid":
            payload["cancelled_paid"] = True
        publish(self.db, event, "fund", fund.id, payload)
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return outcome

    # ================================================================ queue
    async def _ctx(self, fund: Fund, user_id: uuid.UUID) -> MemberContext:
        return (await self.perms.context(fund.club_id, user_id)).require("fund.payment.confirm")

    async def _txn_out(
        self, rows: list[BankTransaction], *, with_suggestions: bool = True
    ) -> list[BankTransactionOut]:
        sugg: dict[uuid.UUID, list[PaymentIntent]] = {}
        if with_suggestions:
            for t in rows:
                if t.match_status != "unmatched" or t.direction != "in":
                    continue
                sugg[t.id] = list(
                    (
                        await self.db.scalars(
                            select(PaymentIntent)
                            .where(
                                PaymentIntent.fund_id == t.fund_id,
                                PaymentIntent.status.in_(("pending", "expired")),
                                PaymentIntent.amount == t.amount,
                                PaymentIntent.created_at > t.booked_at - SUGGESTION_WINDOW,
                                PaymentIntent.created_at < t.booked_at + SUGGESTION_WINDOW,
                            )
                            .order_by(PaymentIntent.created_at.desc())
                            .limit(5)
                        )
                    ).all()
                )
        names = await names_of(
            self.db,
            [t.user_id for t in rows] + [p.user_id for ps in sugg.values() for p in ps],
        )
        return [
            BankTransactionOut(
                id=t.id,
                provider=t.provider,
                amount=t.amount,
                direction=t.direction,
                content=t.content,
                booked_at=t.booked_at,
                match_status=t.match_status,
                flags=list(t.flags or []),
                processed=t.processed_at is not None,
                user_id=t.user_id,
                user_name=names.get(t.user_id) if t.user_id else None,
                entry_id=t.entry_id,
                assigned_by=t.assigned_by,
                note=t.note,
                proof_media_id=t.proof_media_id,
                created_at=t.created_at,
                suggestions=[
                    IntentSuggestionOut(
                        intent_id=p.id,
                        user_id=p.user_id,
                        user_name=names.get(p.user_id),
                        amount=p.amount,
                        transfer_content=p.transfer_content,
                        status=p.status,
                        created_at=p.created_at,
                        expires_at=p.expires_at,
                        proof_media_id=p.proof_media_id,
                    )
                    for p in sugg.get(t.id, [])
                ],
            )
            for t in rows
        ]

    async def queue(
        self,
        fund_id: uuid.UUID,
        user_id: uuid.UUID,
        match_status: str | None,
        page: PageParams,
    ) -> Page[BankTransactionOut]:
        fund = await self.ledger.fund(fund_id)
        await self._ctx(fund, user_id)
        stmt = select(BankTransaction).where(BankTransaction.fund_id == fund.id)
        if match_status:
            stmt = stmt.where(BankTransaction.match_status == match_status)
        if page.cursor:
            at, id_ = decode_cursor(page.cursor)
            try:
                at_dt, cid = datetime.fromisoformat(at), uuid.UUID(id_)
            except ValueError:
                raise AppError(400, "INVALID_CURSOR", "Cursor không hợp lệ.") from None
            stmt = stmt.where(
                or_(
                    BankTransaction.booked_at < at_dt,
                    and_(BankTransaction.booked_at == at_dt, BankTransaction.id < cid),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    stmt.order_by(
                        BankTransaction.booked_at.desc(), BankTransaction.id.desc()
                    ).limit(page.limit + 1)
                )
            ).all()
        )
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        return Page(
            items=await self._txn_out(rows),
            next_cursor=encode_cursor(rows[-1].booked_at.isoformat(), rows[-1].id)
            if more and rows
            else None,
        )

    async def _check_target(
        self,
        fund: Fund,
        actor: User,
        user_id: uuid.UUID,
        allocations: dict[uuid.UUID, int],
        amount: int,
    ) -> dict[str, int]:
        if user_id == actor.id:
            raise self_confirm()
        if (
            await self.db.scalar(
                select(ClubMember.id).where(
                    ClubMember.club_id == fund.club_id, ClubMember.user_id == user_id
                )
            )
            is None
        ):
            raise AppError(422, "MEMBER_NOT_FOUND", "Người này không phải thành viên CLB.")
        total = 0
        for cid, amt in allocations.items():
            c = await self.db.get(Charge, cid)
            if (
                c is None
                or c.fund_id != fund.id
                or c.user_id != user_id
                or c.status not in OPEN_CHARGE_STATUSES
                or amt > c.outstanding
            ):
                raise AppError(
                    422,
                    "CHARGE_NOT_OPEN",
                    "Khoản phải thu đã được trả hoặc không thuộc thành viên này.",
                    {"id": str(cid)},
                )
            total += amt
        if total > amount:
            raise AppError(
                422,
                "ALLOCATION_EXCEEDS_AMOUNT",
                "Tổng phân bổ vượt quá số tiền giao dịch.",
                {"amount": amount, "allocated": total},
            )
        return {str(k): int(v) for k, v in allocations.items()}

    async def _locked_txn(self, txn_id: uuid.UUID) -> tuple[Fund, BankTransaction]:
        fund_id = await self.db.scalar(
            select(BankTransaction.fund_id).where(BankTransaction.id == txn_id)
        )
        if fund_id is None:
            raise txn_not_found()
        fund = await self.ledger.fund(fund_id, lock=True)
        txn = await self.db.scalar(
            select(BankTransaction)
            .where(BankTransaction.id == txn_id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        assert txn is not None
        return fund, txn

    async def _book(
        self,
        fund: Fund,
        txn: BankTransaction,
        user_id: uuid.UUID,
        allocations: dict[str, int],
        *,
        actor_id: uuid.UUID,
        memo: str,
    ) -> Receipt:
        rec = await self.charges.receive(
            fund,
            user_id,
            txn.amount,
            allocations,
            ref_type="bank_transaction",
            ref_id=txn.id,
            memo=memo,
            actor_id=actor_id,
            occurred_at=txn.booked_at,
        )
        txn.user_id, txn.entry_id = user_id, rec.entry_id
        await self.db.flush()
        await self.standing.evaluate(fund, user_id)
        publish(
            self.db,
            "fund.payment_confirmed",
            "fund",
            fund.id,
            {
                "bank_transaction_id": str(txn.id),
                "user_id": str(user_id),
                "amount": txn.amount,
                "applied": rec.applied,
                "to_credit": rec.to_credit,
            },
        )
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return rec

    async def assign(
        self,
        txn_id: uuid.UUID,
        user: User,
        data: AssignIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ReceiptOut:
        """UC-08-04 main flow and A3 ("Thu khác")."""
        fund, txn = await self._locked_txn(txn_id)
        await self._ctx(fund, user.id)
        ch = await step_up.consume(
            user, "fund.payment.confirm", step_up_token, data.model_dump(mode="json")
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        if txn.match_status != "unmatched":
            raise already_matched()
        if txn.direction != "in":
            raise AppError(
                409,
                "BANK_TXN_NOT_INCOMING",
                "Đây là giao dịch tiền ra, không thể ghi nhận là khoản thu.",
            )
        before = {"match_status": txn.match_status, "flags": list(txn.flags or [])}
        if data.income_other:
            if data.user_id is not None or data.allocations:
                raise AppError(
                    422,
                    "VALIDATION_ERROR",
                    "Khoản thu khác không gắn với thành viên.",
                    {"field": "income_other"},
                )
            entry = await self.ledger.post(
                fund,
                "adjust",
                [
                    (await self.ledger.bank(fund.id), txn.amount),
                    (await self.ledger.account(fund.id, "income_other"), -txn.amount),
                ],
                ref_type="bank_transaction",
                ref_id=txn.id,
                memo=data.note,
                actor_id=user.id,
            )
            rec = Receipt(entry.id)
            txn.user_id, txn.entry_id = None, entry.id
            publish(
                self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache}
            )
        else:
            if data.user_id is None:
                raise AppError(
                    422,
                    "VALIDATION_ERROR",
                    "Hãy chọn thành viên đã nộp tiền.",
                    {"field": "user_id"},
                )
            allocations = await self._check_target(
                fund, user, data.user_id, data.allocations, txn.amount
            )
            rec = await self._book(
                fund, txn, data.user_id, allocations, actor_id=user.id, memo=data.note
            )
        now = utcnow()
        txn.match_status, txn.assigned_by, txn.note = "manual", user.id, data.note
        txn.processed_at = txn.processed_at or now
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "payment.manual_confirm",
            "bank_transaction",
            txn.id,
            before,
            {
                "match_status": "manual",
                "user_id": data.user_id,
                "amount": txn.amount,
                "allocations": rec.applied,
                "income_other": data.income_other,
                "entry_id": rec.entry_id,
                "note": data.note,
            },
        )
        return ReceiptOut(
            bank_transaction=(await self._txn_out([txn], with_suggestions=False))[0],
            entry_id=rec.entry_id,
            applied=rec.applied,
            to_credit=rec.to_credit,
            credit_applied=rec.credit_applied,
        )

    async def ignore(
        self,
        txn_id: uuid.UUID,
        user: User,
        data: IgnoreIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> BankTransactionOut:
        """UC-08-04 A3 / UC-08-13 A2: not the club's money (test webhook, outsider refunded)."""
        fund, txn = await self._locked_txn(txn_id)
        await self._ctx(fund, user.id)
        ch = await step_up.consume(
            user, "fund.payment.confirm", step_up_token, data.model_dump(mode="json")
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        if txn.match_status != "unmatched":
            raise already_matched()
        txn.match_status, txn.assigned_by, txn.note = "ignored", user.id, data.reason
        txn.processed_at = txn.processed_at or utcnow()
        if data.receipt_media_id:
            txn.proof_media_id = data.receipt_media_id
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "payment.ignore",
            "bank_transaction",
            txn.id,
            {"match_status": "unmatched"},
            {"match_status": "ignored", "amount": txn.amount, "reason": data.reason},
        )
        return (await self._txn_out([txn], with_suggestions=False))[0]

    async def manual_receipt(
        self,
        fund_id: uuid.UUID,
        user: User,
        data: ManualReceiptIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ReceiptOut:
        """UC-08-04 A1: a receipt that did not come through the webhook (proof required)."""
        fund = await self.ledger.fund(fund_id)
        await self._ctx(fund, user.id)
        ch = await step_up.consume(
            user, "fund.payment.confirm", step_up_token, data.model_dump(mode="json")
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        fund = await self.ledger.lock(fund)
        if fund.bank_linked_at is None:
            raise not_linked()
        if data.proof_media_id is None:
            raise AppError(
                422,
                "PROOF_REQUIRED",
                "Cần ảnh biên lai hoặc sao kê để ghi nhận khoản thu.",
            )
        booked_at = _aware(data.booked_at)
        if booked_at > utcnow() + timedelta(minutes=5):
            raise AppError(
                422,
                "VALIDATION_ERROR",
                "Thời điểm nhận tiền không được ở tương lai.",
                {"field": "booked_at"},
            )
        allocations = await self._check_target(
            fund, user, data.user_id, data.allocations, data.amount
        )
        now = utcnow()
        txn = BankTransaction(
            fund_id=fund.id,
            provider="manual",
            provider_txn_id=f"manual:{uuid.uuid4()}",
            amount=data.amount,
            direction="in",
            content=(data.note or "")[:500],
            booked_at=booked_at,
            match_status="manual",
            processed_at=now,
            attempts=0,
            flags=[],
            assigned_by=user.id,
            note=data.note,
            proof_media_id=data.proof_media_id,
        )
        self.db.add(txn)
        await self.db.flush()
        rec = await self._book(
            fund,
            txn,
            data.user_id,
            allocations,
            actor_id=user.id,
            memo=data.note or "Ghi nhận khoản thu thủ công",
        )
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "payment.manual_receipt",
            "bank_transaction",
            txn.id,
            None,
            {
                "user_id": data.user_id,
                "amount": data.amount,
                "booked_at": booked_at,
                "allocations": rec.applied,
                "entry_id": rec.entry_id,
                "proof_media_id": data.proof_media_id,
            },
        )
        return ReceiptOut(
            bank_transaction=(await self._txn_out([txn], with_suggestions=False))[0],
            entry_id=rec.entry_id,
            applied=rec.applied,
            to_credit=rec.to_credit,
            credit_applied=rec.credit_applied,
        )
