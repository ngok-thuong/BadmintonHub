"""FundService (F08 UC-08-01, UC-08-12): overview, bank account link, opening balance, finance
policy, cash-flow summary, public ledger and entry detail."""

import hashlib
import hmac
import secrets
import uuid
from collections import defaultdict
from collections.abc import Iterable, Sequence
from datetime import date, datetime, timedelta
from typing import Any

from sqlalchemy import and_, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.core.security import decrypt_field, encrypt_field
from app.models import (
    BankTransaction,
    Charge,
    Club,
    ExpenseRequest,
    Fund,
    FundHold,
    JournalEntry,
    LedgerAccount,
    PaymentIntent,
    PlayerProfile,
    Posting,
    Session,
    User,
)
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund import (
    BankAccountIn,
    BankAccountOut,
    CategoryOut,
    ChargeOut,
    CountAmountOut,
    DuesProgressOut,
    FinancePolicyIn,
    FinancePolicyOut,
    FundBankOut,
    FundCapsOut,
    FundOverviewOut,
    FundSummaryOut,
    HoldOut,
    JournalEntryOut,
    LedgerRowOut,
    LedgerType,
    MonthSummaryOut,
    MyFundOut,
    OpeningBalanceIn,
    PostingOut,
)
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.ledger import LedgerService, period_of, vn_today
from app.services.fund.vietqr import BANKS, bank_name
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService
from app.services.rbac.step_up import StepUpService
from app.services.sessions.rules import VN_TZ

RECONCILE_DELAY = timedelta(hours=6)  # UC-08-01 A2
WEBHOOK_SECRET_OVERLAP = timedelta(hours=24)  # BR-08-14: old + new secret both accepted


def webhook_secrets(fund: Fund) -> list[str]:
    """Secrets a bank webhook may be signed with: the current one, plus the replaced one
    until its overlap window ends (BR-08-14)."""
    out = [decrypt_field(fund.webhook_secret_enc)] if fund.webhook_secret_enc else []
    exp = fund.webhook_secret_prev_expires_at
    if fund.webhook_secret_prev_enc and exp is not None and exp > utcnow():
        out.append(decrypt_field(fund.webhook_secret_prev_enc))
    return out


def account_hash(account_no: str) -> str:
    key = (settings.field_encryption_key or settings.jwt_secret or "dev").encode()
    return hmac.new(key, f"bank:{account_no}".encode(), hashlib.sha256).hexdigest()


def mask(account_no: str) -> str:
    return f"•••• {account_no[-4:]}"


def not_linked() -> AppError:
    return AppError(409, "FUND_BANK_NOT_LINKED", "Quỹ CLB chưa liên kết tài khoản ngân hàng.")


async def names_of(db: AsyncSession, user_ids: Iterable[uuid.UUID | None]) -> dict[uuid.UUID, str]:
    ids = {u for u in user_ids if u is not None}
    if not ids:
        return {}
    rows = await db.execute(
        select(User.id, PlayerProfile.display_name, User.full_name)
        .outerjoin(PlayerProfile, PlayerProfile.user_id == User.id)
        .where(User.id.in_(ids))
    )
    return {uid: (dn or fn or "Thành viên") for uid, dn, fn in rows.all()}


def caps_of(ctx: MemberContext) -> FundCapsOut:
    c = ctx.can
    return FundCapsOut(
        topup=c("fund.topup"),
        view_debts=c("members.view_debt"),
        confirm_payments=c("fund.payment.confirm"),
        create_expense=c("fund.expense.create"),
        approve_expense=c("fund.expense.approve"),
        remind=c("fund.charge.remind"),
        pay_expense=c("fund.expense.pay"),
        refund=c("fund.refund"),
        reverse=c("fund.entry.reverse"),
        waive=c("fund.charge.waive"),
        grant_grace=c("fund.grace.grant"),
        update_policy=c("fund.policy.update"),
        update_account=c("fund.account.update"),
    )


def charge_out(c: Charge, today: date | None = None) -> ChargeOut:
    today = today or vn_today()
    return ChargeOut(
        id=c.id,
        user_id=c.user_id,
        kind=c.kind,
        title=c.title,
        period=c.period,
        session_id=c.session_id,
        amount=c.amount,
        paid_amount=c.paid_amount,
        waived_amount=c.waived_amount,
        outstanding=c.outstanding if c.status in OPEN_CHARGE_STATUSES else 0,
        due_date=c.due_date,
        overdue=c.status in OPEN_CHARGE_STATUSES and c.due_date < today,
        status=c.status,
        created_at=c.created_at,
    )


class FundService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    async def context_of_fund(
        self, fund_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[Fund, MemberContext]:
        fund = await self.ledger.fund(fund_id)
        return fund, await self.perms.context(fund.club_id, user_id)

    # --------------------------------------------------------------- overview
    async def overview(self, club_id: uuid.UUID, user_id: uuid.UUID) -> FundOverviewOut:
        ctx = (await self.perms.context(club_id, user_id)).require("fund.view")
        fund = await self.ledger.fund_of_club(club_id)
        return await self._overview(fund, ctx)

    async def _overview(
        self, fund: Fund, ctx: MemberContext, *, with_account_no: bool = True
    ) -> FundOverviewOut:
        now = utcnow()
        today = vn_today(now)
        club: Club = ctx.club
        bank = None
        if fund.bank_linked_at and fund.bank_code and fund.account_masked:
            bank = FundBankOut(
                bank_code=fund.bank_code,
                bank_name=bank_name(fund.bank_code),
                account_masked=fund.account_masked,
                account_holder=fund.account_holder or "",
                account_no=decrypt_field(fund.account_no_enc)
                if with_account_no and fund.account_no_enc and ctx.is_member
                else None,
            )
        period = period_of(today)
        dues_rows = (
            await self.db.execute(
                select(Charge.status, func.count())
                .where(
                    Charge.fund_id == fund.id,
                    Charge.kind == "monthly_dues",
                    Charge.period == period,
                )
                .group_by(Charge.status)
            )
        ).all()
        dues = None
        if dues_rows:
            total = sum(n for _, n in dues_rows)
            paid = sum(n for st, n in dues_rows if st in ("paid", "waived"))
            dues = DuesProgressOut(period=period, paid=paid, total=total)
        me = MyFundOut(
            debt=await self.charges.debt(fund.id, ctx.user_id),
            credit=await self.ledger.credit_of(fund.id, ctx.user_id),
            standing=ctx.member.standing if ctx.member else None,
            open_charges=int(
                await self.db.scalar(
                    select(func.count()).where(
                        Charge.fund_id == fund.id,
                        Charge.user_id == ctx.user_id,
                        Charge.status.in_(OPEN_CHARGE_STATUSES),
                    )
                )
                or 0
            ),
        )
        out = FundOverviewOut(
            id=fund.id,
            club_id=fund.club_id,
            bank_linked=bank is not None,
            bank=bank,
            transfer_prefix=fund.transfer_prefix,
            balance=fund.balance_cache,
            held=fund.held_cache,
            available=fund.balance_cache - fund.held_cache,
            last_reconciled_at=fund.last_reconciled_at,
            reconcile_delayed=bool(
                fund.webhook_provider
                and fund.last_reconciled_at
                and now - fund.last_reconciled_at > RECONCILE_DELAY
            ),
            webhook_enabled=fund.webhook_provider is not None,
            opening_balance_set=fund.opening_balance_at is not None,
            monthly_dues=club.monthly_dues or 0,
            dues=dues,
            me=me,
            caps=caps_of(ctx),
        )
        if ctx.can("fund.expense.approve"):
            n, amt = (
                await self.db.execute(
                    select(func.count(), func.coalesce(func.sum(ExpenseRequest.amount), 0)).where(
                        ExpenseRequest.fund_id == fund.id, ExpenseRequest.status == "pending"
                    )
                )
            ).one()
            out.pending_approvals = CountAmountOut(count=n, amount=int(amt))
        if ctx.can("fund.payment.confirm"):
            n, amt = (
                await self.db.execute(
                    select(func.count(), func.coalesce(func.sum(BankTransaction.amount), 0)).where(
                        BankTransaction.fund_id == fund.id,
                        BankTransaction.match_status == "unmatched",
                        BankTransaction.direction == "in",
                    )
                )
            ).one()
            out.unmatched = CountAmountOut(count=n, amount=int(amt))
        return out

    # ------------------------------------------------------------ bank link
    async def link_bank(
        self,
        club_id: uuid.UUID,
        user: User,
        data: BankAccountIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> BankAccountOut:
        """Chairman links (or changes) the club's bank account (fund.account.update, L2).
        F08 Q-08: changing it later needs support in production; MVP lets the chairman do it
        with step-up and an audit row."""
        ctx = (await self.perms.context(club_id, user.id)).require("fund.account.update")
        if data.bank_code not in BANKS:
            raise AppError(
                422,
                "BANK_NOT_SUPPORTED",
                "Ngân hàng chưa được hỗ trợ.",
                {"supported": sorted(BANKS)},
            )
        # The rotate flag joins the step-up payload only when set: bodies bound before it
        # existed keep their hash.
        keep_flag = data.rotate_webhook_secret
        body = data.model_dump(exclude=None if keep_flag else {"rotate_webhook_secret"})
        ch = await step_up.consume(user, "fund.account.update", step_up_token, body)
        actor.auth_method, actor.step_up_id = "otp", ch.id
        fund = await self.ledger.fund_of_club(club_id, lock=True)
        h = account_hash(data.account_no)
        other = await self.db.scalar(
            select(Fund.id).where(Fund.account_no_hash == h, Fund.id != fund.id)
        )
        if other is not None:
            raise AppError(
                409, "BANK_ACCOUNT_IN_USE", "Tài khoản này đã liên kết với một CLB khác."
            )
        before = {
            "bank_code": fund.bank_code,
            "account_masked": fund.account_masked,
            "webhook_provider": fund.webhook_provider,
        }
        fund.bank_code = data.bank_code
        fund.account_no_enc = encrypt_field(data.account_no)
        fund.account_no_hash = h
        fund.account_masked = mask(data.account_no)
        fund.account_holder = data.account_holder.strip().upper()
        if data.transfer_prefix:
            fund.transfer_prefix = data.transfer_prefix
        secret = None
        rotated = False
        if data.webhook_provider and data.webhook_provider != fund.webhook_provider:
            # New provider: the old secret belongs to another service, nothing to overlap.
            secret = secrets.token_urlsafe(32)
            fund.webhook_secret_enc = encrypt_field(secret)
            fund.webhook_secret_prev_enc = fund.webhook_secret_prev_expires_at = None
        elif data.webhook_provider and data.rotate_webhook_secret:
            # BR-08-14: same provider, new secret; the replaced one is accepted for 24 h.
            # Rotating again inside the window drops the oldest secret (at most two).
            secret = secrets.token_urlsafe(32)
            rotated = fund.webhook_secret_enc is not None
            fund.webhook_secret_prev_enc = fund.webhook_secret_enc
            fund.webhook_secret_prev_expires_at = (
                utcnow() + WEBHOOK_SECRET_OVERLAP if rotated else None
            )
            fund.webhook_secret_enc = encrypt_field(secret)
        if not data.webhook_provider:
            fund.webhook_secret_enc = None
            fund.webhook_secret_prev_enc = fund.webhook_secret_prev_expires_at = None
        fund.webhook_provider = data.webhook_provider
        fund.bank_linked_at = fund.bank_linked_at or utcnow()
        await self.db.flush()
        await AuditService(self.db).record(
            club_id,
            actor,
            "fund.account.update",
            "fund",
            fund.id,
            before,
            {
                "bank_code": fund.bank_code,
                "account_masked": fund.account_masked,
                "webhook_provider": fund.webhook_provider,
                **({"webhook_secret_rotated": True} if rotated else {}),
            },
        )
        return BankAccountOut(
            fund=await self._overview(fund, ctx),
            webhook_secret=secret,
            webhook_url=f"/api/v1/webhooks/bank/{fund.webhook_provider}" if secret else None,
        )

    async def opening_balance(
        self,
        fund_id: uuid.UUID,
        user: User,
        data: OpeningBalanceIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> FundOverviewOut:
        """T13: money already in the club account when it starts using the app (once)."""
        fund, ctx = await self.context_of_fund(fund_id, user.id)
        ctx.require("fund.account.update")
        fund = await self.ledger.lock(fund)
        if fund.bank_linked_at is None:
            raise not_linked()
        if fund.opening_balance_at is not None:
            raise AppError(409, "OPENING_BALANCE_ALREADY_SET", "Số dư đầu kỳ đã được ghi.")
        ch = await step_up.consume(user, "fund.opening_balance", step_up_token, data.model_dump())
        actor.auth_method, actor.step_up_id = "otp", ch.id
        entry = await self.ledger.post(
            fund,
            "opening_balance",
            [
                (await self.ledger.bank(fund.id), data.amount),
                (await self.ledger.account(fund.id, "equity"), -data.amount),
            ],
            ref_type="fund",
            ref_id=fund.id,
            memo=data.note or "Số dư đầu kỳ",
            actor_id=user.id,
        )
        fund.opening_balance_at = utcnow()
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.opening_balance",
            "journal_entry",
            entry.id,
            None,
            {"amount": data.amount},
        )
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return await self._overview(fund, ctx)

    # ----------------------------------------------------------------- policy
    async def policy(self, club_id: uuid.UUID, user_id: uuid.UUID) -> FinancePolicyOut:
        ctx = (await self.perms.context(club_id, user_id)).require("fund.view")
        return self._policy_out(ctx.club, await self.standing.policy(club_id))

    @staticmethod
    def _policy_out(club: Club, p: Any) -> FinancePolicyOut:
        return FinancePolicyOut(
            monthly_dues=club.monthly_dues or 0,
            dual_approval_threshold=p.dual_approval_threshold,
            creator_cannot_approve=p.creator_cannot_approve,
            dues_day_of_month=p.dues_day_of_month,
            dues_due_day=p.dues_due_day,
            restrict_after_months_overdue=p.restrict_after_months_overdue,
            restrict_debt_over=p.restrict_debt_over,
            grace_days=p.grace_days,
            cancel_free_hours=p.cancel_free_hours,
            expense_pending_ttl_days=p.expense_pending_ttl_days,
            feed_blocked_when_restricted=p.feed_blocked_when_restricted,
        )

    async def update_policy(
        self,
        club_id: uuid.UUID,
        user: User,
        data: FinancePolicyIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> FinancePolicyOut:
        """PUT /clubs/{id}/finance-policy (fund.policy.update, L2). A new monthly_dues applies
        from the next period (UC-08-08 A3): existing charges never change."""
        ctx = (await self.perms.context(club_id, user.id)).require("fund.policy.update")
        ch = await step_up.consume(
            user, "fund.policy.update", step_up_token, data.model_dump(exclude_none=True)
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        club = await self.perms.club(club_id, lock=True)
        p = await self.standing.policy(club_id)
        before = self._policy_out(club, p).model_dump()
        changes = data.model_dump(exclude_none=True)
        if "monthly_dues" in changes:
            club.monthly_dues = changes.pop("monthly_dues")
        for k, v in changes.items():
            setattr(p, k, v)
        await self.db.flush()
        after = self._policy_out(club, p)
        await AuditService(self.db).record(
            club_id,
            actor,
            "fund.policy.update",
            "club",
            club_id,
            {k: before[k] for k in data.model_dump(exclude_none=True)},
            data.model_dump(exclude_none=True),
        )
        _ = ctx
        return after

    # ---------------------------------------------------------------- summary
    async def summary(self, fund_id: uuid.UUID, user_id: uuid.UUID, months: int) -> FundSummaryOut:
        """BR-08-03: cash flow on ``bank``; an entry and its reversal in the same month cancel."""
        fund, ctx = await self.context_of_fund(fund_id, user_id)
        ctx.require("fund.view")
        today = vn_today()
        first = date(today.year, today.month, 1)
        for _ in range(months - 1):
            first = (first - timedelta(days=1)).replace(day=1)
        since = datetime.combine(first, datetime.min.time(), VN_TZ)
        rows = (
            await self.db.execute(
                select(
                    JournalEntry.id,
                    JournalEntry.reverses_id,
                    JournalEntry.occurred_at,
                    Posting.amount,
                )
                .join(Posting, Posting.entry_id == JournalEntry.id)
                .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
                .where(
                    JournalEntry.fund_id == fund.id,
                    LedgerAccount.type == "bank",
                    JournalEntry.occurred_at >= since,
                )
            )
        ).all()
        month_of = {eid: period_of(at.astimezone(VN_TZ).date()) for eid, _, at, _ in rows}
        cancelled: set[uuid.UUID] = set()
        for eid, rev, _, _ in rows:
            if rev is not None and rev in month_of and month_of[rev] == month_of[eid]:
                cancelled |= {eid, rev}
        inc: dict[str, int] = defaultdict(int)
        out: dict[str, int] = defaultdict(int)
        for eid, _, _, amt in rows:
            if eid in cancelled:
                continue
            if amt > 0:
                inc[month_of[eid]] += amt
            else:
                out[month_of[eid]] += -amt
        periods = []
        d = first
        while d <= today:
            periods.append(period_of(d))
            d = (d.replace(day=28) + timedelta(days=4)).replace(day=1)
        cat_rows = (
            await self.db.execute(
                select(LedgerAccount.category, func.sum(Posting.amount))
                .join(Posting, Posting.account_id == LedgerAccount.id)
                .join(JournalEntry, JournalEntry.id == Posting.entry_id)
                .where(
                    LedgerAccount.fund_id == fund.id,
                    LedgerAccount.type == "expense",
                    JournalEntry.occurred_at
                    >= datetime.combine(
                        date(today.year, today.month, 1), datetime.min.time(), VN_TZ
                    ),
                )
                .group_by(LedgerAccount.category)
            )
        ).all()
        return FundSummaryOut(
            months=[
                MonthSummaryOut(period=p, income=inc[p], expense=out[p], net=inc[p] - out[p])
                for p in periods
            ],
            categories=[
                CategoryOut(category=c, amount=int(v)) for c, v in cat_rows if c and int(v) > 0
            ],
        )

    # ----------------------------------------------------------------- ledger
    async def ledger_page(
        self, fund_id: uuid.UUID, user_id: uuid.UUID, type_: LedgerType, page: PageParams
    ) -> Page[LedgerRowOut]:
        """UC-08-12: entries that touch the bank account, newest first."""
        fund, ctx = await self.context_of_fund(fund_id, user_id)
        ctx.require("fund.view")
        bank_sum = (
            select(Posting.entry_id, func.sum(Posting.amount).label("amt"))
            .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
            .where(LedgerAccount.fund_id == fund.id, LedgerAccount.type == "bank")
            .group_by(Posting.entry_id)
            .subquery()
        )
        stmt = (
            select(JournalEntry, bank_sum.c.amt)
            .join(bank_sum, bank_sum.c.entry_id == JournalEntry.id)
            .where(JournalEntry.fund_id == fund.id)
        )
        if type_ == "in":
            stmt = stmt.where(bank_sum.c.amt > 0)
        elif type_ == "out":
            stmt = stmt.where(bank_sum.c.amt < 0)
        elif type_ == "refund":
            stmt = stmt.where(JournalEntry.kind == "refund")
        if page.cursor:
            at, id_ = decode_cursor(page.cursor)
            try:
                at_dt, cid = datetime.fromisoformat(at), uuid.UUID(id_)
            except ValueError:
                raise AppError(400, "INVALID_CURSOR", "Cursor không hợp lệ.") from None
            stmt = stmt.where(
                or_(
                    JournalEntry.occurred_at < at_dt,
                    and_(JournalEntry.occurred_at == at_dt, JournalEntry.id < cid),
                )
            )
        rows = (
            await self.db.execute(
                stmt.order_by(JournalEntry.occurred_at.desc(), JournalEntry.id.desc()).limit(
                    page.limit + 1
                )
            )
        ).all()
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        items = await self._rows([(e, int(a)) for e, a in rows])
        nxt = (
            encode_cursor(rows[-1][0].occurred_at.isoformat(), rows[-1][0].id)
            if more and rows
            else None
        )
        return Page(items=items, next_cursor=nxt)

    async def _rows(self, entries: list[tuple[JournalEntry, int]]) -> list[LedgerRowOut]:
        if not entries:
            return []
        ids = [e.id for e, _ in entries]
        reversed_ids = set(
            (
                await self.db.scalars(
                    select(JournalEntry.reverses_id).where(JournalEntry.reverses_id.in_(ids))
                )
            ).all()
        )
        # Payout icon: the expense category with the largest share of the entry.
        category_of: dict[uuid.UUID, str] = {}
        for eid, cat, _amt in (
            await self.db.execute(
                select(Posting.entry_id, LedgerAccount.category, Posting.amount)
                .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
                .where(Posting.entry_id.in_(ids), LedgerAccount.type == "expense")
                .order_by(Posting.amount)
            )
        ).all():
            if cat:
                category_of[eid] = cat  # ascending order: the last one written is the largest
        member_of: dict[uuid.UUID, uuid.UUID] = {}
        for eid, uid in (
            await self.db.execute(
                select(Posting.entry_id, LedgerAccount.user_id)
                .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
                .where(Posting.entry_id.in_(ids), LedgerAccount.user_id.is_not(None))
            )
        ).all():
            if uid is not None:
                member_of.setdefault(eid, uid)
        labels = await self._ref_labels([(e.ref_type, e.ref_id) for e, _ in entries])
        receipts = await self._receipts([(e.ref_type, e.ref_id) for e, _ in entries])
        names = await names_of(self.db, [*member_of.values(), *(e.created_by for e, _ in entries)])
        out = []
        for e, amt in entries:
            uid = member_of.get(e.id)
            key = (e.ref_type, e.ref_id)
            out.append(
                LedgerRowOut(
                    id=e.id,
                    kind=e.kind,
                    occurred_at=e.occurred_at,
                    amount=amt,
                    title=e.memo or e.kind,
                    ref_type=e.ref_type,
                    ref_id=e.ref_id,
                    ref_label=labels.get(key),
                    user_id=uid,
                    user_name=names.get(uid) if uid else None,
                    category=category_of.get(e.id),
                    reversed=e.id in reversed_ids,
                    reverses_id=e.reverses_id,
                    has_receipt=bool(receipts.get(key)),
                    recorded_by=names.get(e.created_by) if e.created_by else None,
                )
            )
        return out

    async def _ref_labels(
        self, refs: Sequence[tuple[str | None, uuid.UUID | None]]
    ) -> dict[tuple[str | None, uuid.UUID | None], str]:
        by: dict[str, set[uuid.UUID]] = defaultdict(set)
        for t, i in refs:
            if t and i:
                by[t].add(i)
        out: dict[tuple[str | None, uuid.UUID | None], str] = {}
        if by.get("payment_intent"):
            for i, c in (
                await self.db.execute(
                    select(PaymentIntent.id, PaymentIntent.transfer_content).where(
                        PaymentIntent.id.in_(by["payment_intent"])
                    )
                )
            ).all():
                out[("payment_intent", i)] = c
        if by.get("expense_request"):
            for i, code in (
                await self.db.execute(
                    select(ExpenseRequest.id, ExpenseRequest.code).where(
                        ExpenseRequest.id.in_(by["expense_request"])
                    )
                )
            ).all():
                if code:
                    out[("expense_request", i)] = f"#{code}"
        if by.get("session"):
            for i, t in (
                await self.db.execute(
                    select(Session.id, Session.title).where(Session.id.in_(by["session"]))
                )
            ).all():
                out[("session", i)] = t
        return out

    async def _receipts(
        self, refs: Sequence[tuple[str | None, uuid.UUID | None]]
    ) -> dict[tuple[str | None, uuid.UUID | None], list[uuid.UUID]]:
        out: dict[tuple[str | None, uuid.UUID | None], list[uuid.UUID]] = {}
        exp = {i for t, i in refs if t == "expense_request" and i}
        if exp:
            for i, pr in (
                await self.db.execute(
                    select(ExpenseRequest.id, ExpenseRequest.payout_receipt_media_id).where(
                        ExpenseRequest.id.in_(exp)
                    )
                )
            ).all():
                if pr:
                    out[("expense_request", i)] = [pr]
        txn = {i for t, i in refs if t == "bank_transaction" and i}
        if txn:
            for i, pr in (
                await self.db.execute(
                    select(BankTransaction.id, BankTransaction.proof_media_id).where(
                        BankTransaction.id.in_(txn)
                    )
                )
            ).all():
                if pr:
                    out[("bank_transaction", i)] = [pr]
        return out

    async def entry(self, entry_id: uuid.UUID, user_id: uuid.UUID) -> JournalEntryOut:
        e = await self.db.get(JournalEntry, entry_id)
        if e is None:
            raise AppError(404, "NOT_FOUND", "Không tìm thấy bút toán.")
        fund, ctx = await self.context_of_fund(e.fund_id, user_id)
        ctx.require("fund.view")
        lines = await self.ledger.lines_of(e.id)
        bank_amt = sum(v for a, v in lines if a.type == "bank")
        if bank_amt == 0 and not ctx.can("members.view_debt"):
            # Non-bank entries (charges, waivers) are member-level detail (BR-08-34).
            raise AppError(404, "NOT_FOUND", "Không tìm thấy bút toán.")
        row = (await self._rows([(e, bank_amt)]))[0]
        names = await names_of(self.db, [a.user_id for a, _ in lines])
        rev_by = await self.db.scalar(
            select(JournalEntry.id).where(JournalEntry.reverses_id == e.id)
        )
        receipts = (await self._receipts([(e.ref_type, e.ref_id)])).get((e.ref_type, e.ref_id), [])
        return JournalEntryOut(
            **row.model_dump(),
            memo=e.memo,
            postings=[
                PostingOut(
                    account_type=a.type,
                    category=a.category,
                    user_id=a.user_id,
                    user_name=names.get(a.user_id) if a.user_id else None,
                    amount=v,
                )
                for a, v in lines
            ],
            reversed_by_id=rev_by,
            receipt_media_ids=receipts,
        )

    async def holds(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> list[HoldOut]:
        fund, ctx = await self.context_of_fund(fund_id, user_id)
        ctx.require("fund.view")
        holds = list(
            (
                await self.db.scalars(
                    select(FundHold)
                    .where(FundHold.fund_id == fund.id, FundHold.status == "active")
                    .order_by(FundHold.created_at.desc())
                )
            ).all()
        )
        labels = await self._ref_labels(
            [("session", h.session_id) for h in holds if h.session_id]
            + [("expense_request", h.expense_request_id) for h in holds if h.expense_request_id]
        )
        return [
            HoldOut(
                id=h.id,
                amount=h.amount,
                reason=h.reason,
                session_id=h.session_id,
                expense_request_id=h.expense_request_id,
                label=labels.get(("session", h.session_id))
                or labels.get(("expense_request", h.expense_request_id))
                or "Tạm giữ",
                created_at=h.created_at,
            )
            for h in holds
        ]

    # ---------------------------------------------------------------- charges
    async def list_charges(
        self,
        fund_id: uuid.UUID,
        user_id: uuid.UUID,
        *,
        of_user: uuid.UUID | None,
        open_only: bool,
        page: PageParams,
    ) -> Page[ChargeOut]:
        """A member sees their own charges; ``members.view_debt`` sees anyone's (BR-08-34)."""
        fund, ctx = await self.context_of_fund(fund_id, user_id)
        ctx.require("fund.view")
        target = of_user or user_id
        if target != user_id:
            ctx.require("members.view_debt")
        stmt = select(Charge).where(Charge.fund_id == fund.id, Charge.user_id == target)
        if open_only:
            stmt = stmt.where(Charge.status.in_(OPEN_CHARGE_STATUSES))
        if page.cursor:
            at, id_ = decode_cursor(page.cursor)
            stmt = stmt.where(
                or_(
                    Charge.created_at < datetime.fromisoformat(at),
                    and_(
                        Charge.created_at == datetime.fromisoformat(at), Charge.id < uuid.UUID(id_)
                    ),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    stmt.order_by(Charge.created_at.desc(), Charge.id.desc()).limit(page.limit + 1)
                )
            ).all()
        )
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        today = vn_today()
        return Page(
            items=[charge_out(c, today) for c in rows],
            next_cursor=encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
            if more and rows
            else None,
        )
