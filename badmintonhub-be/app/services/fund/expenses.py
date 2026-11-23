"""ExpenseService (F08 UC-08-05…07): expense requests, 1- or 2-step approval, payout record.

Approval rules (BR-08-20…26):
- ``required_approvals`` = 2 when amount ≥ ``dual_approval_threshold``, frozen at submit.
- 1 step: the chairman, or a treasurer whose ``scope.approval_limit`` ≥ amount.
- 2 steps: two different people, neither the creator, one of them the chairman — unless the
  chairman created the request, then two other approvers (treasurer + backup treasurer).
- Approving never checks the money (BR-08-26); recording the payout does
  (amount ≤ available + the request's own hold).
"""

import uuid
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any

from sqlalchemy import and_, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.core.permissions import CN, DEFAULT_SCOPE, TQ, role_permissions
from app.models import (
    BankTransaction,
    ClubMember,
    ClubMemberRole,
    ExpenseApproval,
    ExpenseRequest,
    Fund,
    FundHold,
    Session,
    User,
)
from app.schemas.fund_expense import (
    ApprovalOut,
    ApproveIn,
    ApproverOut,
    BeneficiaryIn,
    BeneficiaryOut,
    ExpenseCreateIn,
    ExpenseDetailOut,
    ExpenseOut,
    ExpensePatchIn,
    MarkPaidIn,
    PersonOut,
    RejectIn,
)
from app.services.fund.charges import StandingService
from app.services.fund.funds import mask, names_of
from app.services.fund.ledger import LedgerService, insufficient
from app.services.fund.vietqr import BANKS, bank_name
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService, permission_denied
from app.services.rbac.step_up import StepUpService

MIN_AMOUNT, MAX_AMOUNT = 1_000, 100_000_000  # BR-08-27
APPROVED_PAYOUT_REMIND = timedelta(days=7)  # UC-08-07 A4
APPROVED_TTL = timedelta(days=30)


@dataclass(frozen=True)
class Approver:
    user_id: uuid.UUID
    role: str
    limit: int | None  # None = unlimited (chairman)


def approval_limit(role: str | None, scope: dict[str, Any]) -> int | None:
    if role == CN:
        return None
    default = DEFAULT_SCOPE[TQ]["approval_limit"] if role == TQ else 0
    try:
        return int(scope.get("approval_limit", default))
    except (TypeError, ValueError):
        return 0


def restricted_debt() -> AppError:
    return AppError(
        403,
        "MEMBER_RESTRICTED_DEBT",
        "Bạn đang bị hạn chế do còn nợ quỹ. Hãy thanh toán để tạo phiếu chi.",
    )


def expense_not_found() -> AppError:
    return AppError(404, "EXPENSE_NOT_FOUND", "Không tìm thấy phiếu chi.")


def not_pending(req: ExpenseRequest) -> AppError:
    return AppError(
        409, "EXPENSE_NOT_PENDING", "Phiếu chi không còn chờ duyệt.", {"status": req.status}
    )


def step_rule_error(
    req: ExpenseRequest,
    role: str | None,
    limit: int | None,
    prior_roles: list[str],
    creator_role: str | None,
) -> AppError | None:
    """BR-08-22/23 for one more approval by someone with ``role`` / ``limit``."""
    if req.required_approvals == 1:
        if role == CN or (limit is not None and limit >= req.amount):
            return None
        return AppError(
            403,
            "EXPENSE_APPROVER_LIMIT_EXCEEDED",
            "Số tiền vượt hạn mức duyệt của bạn.",
            {"approval_limit": limit or 0, "amount": req.amount},
        )
    if creator_role == CN:
        return None
    if prior_roles and CN not in prior_roles and role != CN:
        return AppError(
            403,
            "EXPENSE_CHAIRMAN_REQUIRED",
            "Khoản chi từ ngưỡng duyệt 2 cấp cần Chủ nhiệm duyệt một bước.",
        )
    return None


class ExpenseService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.standing = StandingService(db)

    # ---------------------------------------------------------------- helpers
    async def _fund_ctx(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> tuple[Fund, MemberContext]:
        fund = await self.ledger.fund(fund_id)
        return fund, await self.perms.context(fund.club_id, user_id)

    async def _load(
        self, expense_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> tuple[ExpenseRequest, Fund, MemberContext]:
        stmt = select(ExpenseRequest).where(ExpenseRequest.id == expense_id)
        if lock:
            stmt = stmt.with_for_update().execution_options(populate_existing=True)
        req = await self.db.scalar(stmt)
        if req is None:
            raise expense_not_found()
        fund, ctx = await self._fund_ctx(req.fund_id, user_id)
        ctx.require("fund.view")
        if req.status == "draft" and req.requested_by != user_id:
            raise expense_not_found()  # drafts are private to their creator (UC-08-05 A1)
        return req, fund, ctx

    async def role_of(self, club_id: uuid.UUID, user_id: uuid.UUID) -> str | None:
        return await self.db.scalar(
            select(ClubMemberRole.role)
            .join(ClubMember, ClubMember.id == ClubMemberRole.club_member_id)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.user_id == user_id,
                ClubMember.status == "active",
                ClubMemberRole.revoked_at.is_(None),
            )
        )

    async def approvers(self, club_id: uuid.UUID) -> list[Approver]:
        """Active members whose effective permissions include ``fund.expense.approve``."""
        rows = await self.db.execute(
            select(
                ClubMember.user_id, ClubMember.standing, ClubMemberRole.role, ClubMemberRole.scope
            )
            .join(
                ClubMemberRole,
                and_(
                    ClubMemberRole.club_member_id == ClubMember.id,
                    ClubMemberRole.revoked_at.is_(None),
                ),
            )
            .where(ClubMember.club_id == club_id, ClubMember.status == "active")
        )
        out = []
        for uid, standing, role, scope in rows.all():
            if "fund.expense.approve" in role_permissions(role, standing):
                out.append(Approver(uid, role, approval_limit(role, dict(scope or {}))))
        return out

    async def _approvals(self, ids: list[uuid.UUID]) -> dict[uuid.UUID, list[ExpenseApproval]]:
        out: dict[uuid.UUID, list[ExpenseApproval]] = defaultdict(list)
        if not ids:
            return out
        rows = await self.db.scalars(
            select(ExpenseApproval)
            .where(ExpenseApproval.expense_request_id.in_(ids))
            .order_by(ExpenseApproval.step)
        )
        for a in rows.all():
            out[a.expense_request_id].append(a)
        return out

    def _validate(self, data: dict[str, Any]) -> None:
        amount = data.get("amount")
        if amount is None or not (MIN_AMOUNT <= int(amount) <= MAX_AMOUNT):
            raise AppError(
                422,
                "EXPENSE_AMOUNT_INVALID",
                "Số tiền chi phải từ 1.000 ₫ đến 100.000.000 ₫.",
                {"min": MIN_AMOUNT, "max": MAX_AMOUNT},
            )
        if data.get("payout_mode") == "direct_payee" and not data.get("beneficiary"):
            raise validation_error("beneficiary", "Cần thông tin người nhận.")

    @staticmethod
    def _beneficiary(b: BeneficiaryIn | None) -> dict[str, Any]:
        if b is None:
            return {}
        if b.bank_code not in BANKS:
            raise AppError(
                422,
                "BANK_NOT_SUPPORTED",
                "Ngân hàng chưa được hỗ trợ.",
                {"supported": sorted(BANKS)},
            )
        # Only the masked number is kept (BR-08-40, NFR-08-03).
        return {
            "name": b.name.strip(),
            "bank_code": b.bank_code,
            "account_masked": mask(b.account_no),
        }

    async def _check_session(self, fund: Fund, session_id: uuid.UUID | None) -> None:
        if session_id is None:
            return
        club_id = await self.db.scalar(select(Session.club_id).where(Session.id == session_id))
        if club_id != fund.club_id:
            raise AppError(404, "SESSION_NOT_FOUND", "Không tìm thấy buổi giao lưu trong CLB.")

    # ----------------------------------------------------------------- output
    async def _outs(
        self, reqs: list[ExpenseRequest], ctx: MemberContext
    ) -> tuple[list[ExpenseOut], dict[uuid.UUID, list[ExpenseApproval]], dict[uuid.UUID, str]]:
        approvals = await self._approvals([r.id for r in reqs])
        people = {r.requested_by for r in reqs} | {r.paid_by for r in reqs if r.paid_by}
        people |= {a.approver_id for v in approvals.values() for a in v}
        names = await names_of(self.db, people)
        creator_roles: dict[uuid.UUID, str | None] = {}
        can_approve_key = ctx.can("fund.expense.approve")
        outs = []
        for r in reqs:
            apps = approvals.get(r.id, [])
            can = False
            if can_approve_key and r.status == "pending" and r.requested_by != ctx.user_id:
                if all(a.approver_id != ctx.user_id for a in apps):
                    if r.requested_by not in creator_roles:
                        creator_roles[r.requested_by] = await self.role_of(
                            ctx.club.id, r.requested_by
                        )
                    can = (
                        step_rule_error(
                            r,
                            ctx.role,
                            approval_limit(ctx.role, ctx.scope),
                            [a.approver_role for a in apps if a.decision == "approve"],
                            creator_roles[r.requested_by],
                        )
                        is None
                    )
            b = r.beneficiary or {}
            outs.append(
                ExpenseOut(
                    id=r.id,
                    fund_id=r.fund_id,
                    code=r.code,
                    title=r.title,
                    description=r.description,
                    category=r.category,
                    amount=r.amount,
                    payout_mode=r.payout_mode,
                    beneficiary=BeneficiaryOut(
                        name=b["name"],
                        bank_code=b["bank_code"],
                        bank_name=bank_name(b["bank_code"]),
                        account_masked=b["account_masked"],
                    )
                    if b
                    else None,
                    requested_by=PersonOut(
                        user_id=r.requested_by, name=names.get(r.requested_by, "Thành viên")
                    ),
                    required_approvals=r.required_approvals,
                    approvals_done=sum(1 for a in apps if a.decision == "approve"),
                    status=r.status,
                    session_id=r.session_id,
                    receipt_media_ids=list(r.receipt_media_ids or []),
                    payout_receipt_media_id=r.payout_receipt_media_id,
                    reject_reason_code=r.reject_reason_code,
                    copied_from_id=r.copied_from_id,
                    submitted_at=r.submitted_at,
                    decided_at=r.decided_at,
                    paid_at=r.paid_at,
                    paid_by=PersonOut(user_id=r.paid_by, name=names.get(r.paid_by, "Thành viên"))
                    if r.paid_by
                    else None,
                    paid_entry_id=r.paid_entry_id,
                    created_at=r.created_at,
                    can_approve=can,
                    approvals=[
                        ApprovalOut(
                            approver_id=a.approver_id,
                            name=names.get(a.approver_id, "Thành viên"),
                            role=a.approver_role,
                            step=a.step,
                            decision=a.decision,
                            reason_code=a.reason_code,
                            note=a.note,
                            decided_at=a.created_at,
                        )
                        for a in apps
                    ],
                )
            )
        return outs, approvals, names

    async def detail_out(
        self, req: ExpenseRequest, fund: Fund, ctx: MemberContext
    ) -> ExpenseDetailOut:
        await self.db.refresh(req)
        (out,), approvals, _names = await self._outs([req], ctx)
        apps = approvals.get(req.id, [])
        flow: list[ApproverOut] = []
        if req.status in ("draft", "pending"):
            decided = {a.approver_id for a in apps}
            prior = [a.approver_role for a in apps if a.decision == "approve"]
            creator_role = await self.role_of(fund.club_id, req.requested_by)
            cands = [
                a
                for a in await self.approvers(fund.club_id)
                if a.user_id != req.requested_by
                and a.user_id not in decided
                and step_rule_error(req, a.role, a.limit, prior, creator_role) is None
            ]
            cand_names = await names_of(self.db, [a.user_id for a in cands])
            flow = [
                ApproverOut(
                    user_id=a.user_id,
                    name=cand_names.get(a.user_id, "Thành viên"),
                    role=a.role,
                    approval_limit=a.limit,
                )
                for a in sorted(cands, key=lambda a: (a.role != CN, -(a.limit or 0)))
            ]
        await self.ledger.refresh(fund)
        available = self.ledger.available(fund)
        return ExpenseDetailOut(
            **out.model_dump(),
            approver_flow=flow,
            available=available,
            available_after=available - req.amount,
        )

    # ------------------------------------------------------------------ reads
    async def list_requests(
        self,
        fund_id: uuid.UUID,
        user_id: uuid.UUID,
        status: str | None,
        page: PageParams,
    ) -> Page[ExpenseOut]:
        """Public inside the club (BR-08-40), except other people's drafts."""
        fund, ctx = await self._fund_ctx(fund_id, user_id)
        ctx.require("fund.view")
        stmt = select(ExpenseRequest).where(
            ExpenseRequest.fund_id == fund.id,
            or_(ExpenseRequest.status != "draft", ExpenseRequest.requested_by == user_id),
        )
        if status:
            stmt = stmt.where(ExpenseRequest.status == status)
        if page.cursor:
            at, id_ = decode_cursor(page.cursor)
            try:
                at_dt, cid = datetime.fromisoformat(at), uuid.UUID(id_)
            except ValueError:
                raise AppError(400, "INVALID_CURSOR", "Cursor không hợp lệ.") from None
            stmt = stmt.where(
                or_(
                    ExpenseRequest.created_at < at_dt,
                    and_(ExpenseRequest.created_at == at_dt, ExpenseRequest.id < cid),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    stmt.order_by(ExpenseRequest.created_at.desc(), ExpenseRequest.id.desc()).limit(
                        page.limit + 1
                    )
                )
            ).all()
        )
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        items, _, _ = await self._outs(rows, ctx)
        return Page(
            items=items,
            next_cursor=encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
            if more and rows
            else None,
        )

    async def get(self, expense_id: uuid.UUID, user_id: uuid.UUID) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user_id)
        return await self.detail_out(req, fund, ctx)

    # ----------------------------------------------------------------- create
    def _require_create(self, ctx: MemberContext) -> None:
        if ctx.is_member and ctx.restricted:  # restricted standing strips the key: check first
            raise restricted_debt()
        ctx.require("fund.expense.create")

    async def create(
        self, fund_id: uuid.UUID, user: User, data: ExpenseCreateIn
    ) -> ExpenseDetailOut:
        fund, ctx = await self._fund_ctx(fund_id, user.id)
        self._require_create(ctx)
        self._validate(data.model_dump())
        await self._check_session(fund, data.session_id)
        req = ExpenseRequest(
            fund_id=fund.id,
            title=data.title.strip(),
            description=data.description,
            category=data.category,
            amount=data.amount,
            payout_mode=data.payout_mode,
            beneficiary=self._beneficiary(data.beneficiary),
            requested_by=user.id,
            required_approvals=1,
            status="draft",
            session_id=data.session_id,
            receipt_media_ids=list(data.receipt_media_ids),
        )
        self.db.add(req)
        await self.db.flush()
        if data.submit:
            await self._submit(fund, req, ctx)
        return await self.detail_out(req, fund, ctx)

    async def patch(
        self, expense_id: uuid.UUID, user: User, data: ExpensePatchIn
    ) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        if req.requested_by != user.id:
            raise permission_denied("fund.expense.create", "Chỉ người tạo được sửa phiếu.")
        if req.status != "draft":
            raise AppError(409, "EXPENSE_NOT_DRAFT", "Chỉ sửa được phiếu nháp.")
        changes = data.model_dump(exclude_unset=True)
        merged = {
            "amount": changes.get("amount", req.amount),
            "payout_mode": changes.get("payout_mode") or req.payout_mode,
            "beneficiary": changes["beneficiary"] if "beneficiary" in changes else req.beneficiary,
        }
        self._validate(merged)
        if "session_id" in changes:
            await self._check_session(fund, data.session_id)
            req.session_id = data.session_id
        for k in ("title", "category", "amount", "payout_mode"):
            if changes.get(k) is not None:
                setattr(req, k, changes[k].strip() if k == "title" else changes[k])
        if "description" in changes:
            req.description = data.description
        if "beneficiary" in changes:
            req.beneficiary = self._beneficiary(data.beneficiary)
        if data.receipt_media_ids is not None:
            req.receipt_media_ids = list(data.receipt_media_ids)
        await self.db.flush()
        return await self.detail_out(req, fund, ctx)

    async def submit(self, expense_id: uuid.UUID, user: User) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        if req.requested_by != user.id:
            raise permission_denied("fund.expense.create", "Chỉ người tạo được gửi phiếu.")
        if req.status != "draft":
            raise AppError(409, "EXPENSE_NOT_DRAFT", "Phiếu đã được gửi.", {"status": req.status})
        self._require_create(ctx)
        await self._submit(fund, req, ctx)
        return await self.detail_out(req, fund, ctx)

    async def _submit(self, fund: Fund, req: ExpenseRequest, ctx: MemberContext) -> None:
        """Freezes ``required_approvals`` and gives the next ``EXP-<n>`` code (fund lock)."""
        fund = await self.ledger.lock(fund)
        policy = await self.standing.policy(fund.club_id)
        required = 2 if req.amount >= policy.dual_approval_threshold else 1
        others = [a for a in await self.approvers(fund.club_id) if a.user_id != req.requested_by]
        if required == 1:
            ok = any(a.role == CN or (a.limit or 0) >= req.amount for a in others)
        elif ctx.role == CN:
            ok = sum(1 for a in others if a.role != CN) >= 2
        else:
            ok = any(a.role == CN for a in others) and len(others) >= 2
        if not ok:  # BR-08-22/23, Q-09
            raise AppError(
                422,
                "EXPENSE_APPROVERS_UNAVAILABLE",
                "CLB chưa có đủ người duyệt hợp lệ cho khoản chi này. "
                "Hãy cử thêm Thủ quỹ dự phòng.",
                {"required_approvals": required},
            )
        fund.expense_seq += 1
        req.code = f"EXP-{fund.expense_seq}"
        req.required_approvals = required
        req.status = "pending"
        req.submitted_at = utcnow()
        await self.db.flush()
        publish(
            self.db,
            "expense.submitted",
            "fund",
            fund.id,
            {
                "expense_request_id": str(req.id),
                "code": req.code,
                "amount": req.amount,
                "requested_by": str(req.requested_by),
                "required_approvals": required,
                "approver_ids": [str(a.user_id) for a in others],
            },
        )

    async def cancel(
        self, expense_id: uuid.UUID, user: User, actor: AuditActor
    ) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        if req.requested_by != user.id:
            raise permission_denied("fund.expense.create", "Chỉ người tạo được huỷ phiếu.")
        if req.status not in ("draft", "pending"):
            raise not_pending(req)
        before = req.status
        req.status = "cancelled"
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "expense.cancel",
            "expense_request",
            req.id,
            {"status": before},
            {"status": "cancelled"},
        )
        publish(
            self.db,
            "expense.updated",
            "fund",
            fund.id,
            {"expense_request_id": str(req.id), "status": "cancelled"},
        )
        return await self.detail_out(req, fund, ctx)

    async def copy(self, expense_id: uuid.UUID, user: User) -> ExpenseDetailOut:
        """UC-08-06 A2: a rejected request is copied into a new draft (new code on submit)."""
        src, fund, ctx = await self._load(expense_id, user.id)
        if src.requested_by != user.id:
            raise permission_denied("fund.expense.create", "Chỉ người tạo được sao chép phiếu.")
        if src.status != "rejected":
            raise AppError(
                409,
                "EXPENSE_NOT_REJECTED",
                "Chỉ sao chép được phiếu đã bị từ chối.",
                {"status": src.status},
            )
        self._require_create(ctx)
        req = ExpenseRequest(
            fund_id=fund.id,
            title=src.title,
            description=src.description,
            category=src.category,
            amount=src.amount,
            payout_mode=src.payout_mode,
            beneficiary=dict(src.beneficiary or {}),
            requested_by=user.id,
            required_approvals=1,
            status="draft",
            session_id=src.session_id,
            receipt_media_ids=list(src.receipt_media_ids or []),
            copied_from_id=src.id,
        )
        self.db.add(req)
        await self.db.flush()
        return await self.detail_out(req, fund, ctx)

    # --------------------------------------------------------------- decisions
    async def approve(
        self,
        expense_id: uuid.UUID,
        user: User,
        data: ApproveIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        if req.requested_by == user.id:  # BR-08-21, I-08 (UC-08-06 KB1: before the key check)
            raise AppError(
                403, "EXPENSE_SELF_APPROVAL_FORBIDDEN", "Bạn không thể tự duyệt phiếu của mình."
            )
        ctx.require("fund.expense.approve")
        apps = (await self._approvals([req.id])).get(req.id, [])
        if req.status in ("approved", "paid"):  # A3: someone was faster
            done = [a for a in apps if a.decision == "approve"]
            names = await names_of(self.db, [a.approver_id for a in done])
            by = [names.get(a.approver_id, "Thành viên") for a in done]
            raise AppError(
                409,
                "EXPENSE_ALREADY_DECIDED",
                f"Phiếu đã được {', '.join(by)} duyệt.",
                {
                    "status": req.status,
                    "approved_by": [
                        {"user_id": str(a.approver_id), "name": n}
                        for a, n in zip(done, by, strict=True)
                    ],
                },
            )
        if req.status != "pending":
            raise not_pending(req)
        if any(a.approver_id == user.id for a in apps):
            raise AppError(
                409, "EXPENSE_DUPLICATE_APPROVER", "Bạn đã duyệt một bước của phiếu này."
            )
        prior = [a.approver_role for a in apps if a.decision == "approve"]
        err = step_rule_error(
            req,
            ctx.role,
            approval_limit(ctx.role, ctx.scope),
            prior,
            await self.role_of(fund.club_id, req.requested_by),
        )
        if err is not None:
            raise err
        ch = await step_up.consume(
            user, f"expense.approve:{req.id}", step_up_token, {"expense_request_id": req.id}
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        step = len(prior) + 1
        self.db.add(
            ExpenseApproval(
                expense_request_id=req.id,
                approver_id=user.id,
                approver_role=ctx.role or "member",
                step=step,
                decision="approve",
                note=data.note,
                step_up_id=ch.id,
            )
        )
        await self.db.flush()
        payload: dict[str, Any] = {
            "expense_request_id": str(req.id),
            "code": req.code,
            "amount": req.amount,
            "approver_id": str(user.id),
            "step": step,
            "required_approvals": req.required_approvals,
            "requested_by": str(req.requested_by),
        }
        hold_id = None
        if step >= req.required_approvals:
            req.status, req.decided_at = "approved", utcnow()
            session_hold = (
                await self.ledger.active_hold(session_id=req.session_id) if req.session_id else None
            )
            if session_hold is None:  # A1 of UC-08-07: the session's hold already covers it
                fund = await self.ledger.lock(fund)
                h = await self.ledger.hold(
                    fund,
                    req.amount,
                    expense_request_id=req.id,
                    reason="expense",
                    check_available=False,  # BR-08-26: approving is never blocked by money
                )
                hold_id = h.id
            await self.db.flush()
            publish(self.db, "expense.approved", "fund", fund.id, payload)
            publish(self.db, "fund.balance_changed", "fund", fund.id, {"held": fund.held_cache})
        else:
            publish(self.db, "expense.step_approved", "fund", fund.id, payload)
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "expense.approve",
            "expense_request",
            req.id,
            {"status": "pending", "approvals": len(prior)},
            {"status": req.status, "step": step, "hold_id": hold_id},
        )
        return await self.detail_out(req, fund, ctx)

    async def reject(
        self, expense_id: uuid.UUID, user: User, data: RejectIn, actor: AuditActor
    ) -> ExpenseDetailOut:
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        if req.requested_by == user.id:
            raise AppError(
                403,
                "EXPENSE_SELF_APPROVAL_FORBIDDEN",
                "Bạn không thể tự từ chối phiếu của mình, hãy huỷ phiếu.",
            )
        ctx.require("fund.expense.approve")
        if req.status != "pending":
            raise not_pending(req)
        if data.reason_code is None:  # BR-08-24
            raise AppError(422, "REJECT_REASON_REQUIRED", "Cần chọn lý do từ chối.")
        apps = (await self._approvals([req.id])).get(req.id, [])
        if any(a.approver_id == user.id for a in apps):
            raise AppError(
                409, "EXPENSE_DUPLICATE_APPROVER", "Bạn đã duyệt một bước của phiếu này."
            )
        self.db.add(
            ExpenseApproval(
                expense_request_id=req.id,
                approver_id=user.id,
                approver_role=ctx.role or "member",
                step=len(apps) + 1,
                decision="reject",
                reason_code=data.reason_code,
                note=data.note,
            )
        )
        req.status, req.decided_at, req.reject_reason_code = "rejected", utcnow(), data.reason_code
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "expense.reject",
            "expense_request",
            req.id,
            {"status": "pending"},
            {"status": "rejected", "reason_code": data.reason_code, "note": data.note},
        )
        publish(
            self.db,
            "expense.rejected",
            "fund",
            fund.id,
            {
                "expense_request_id": str(req.id),
                "code": req.code,
                "amount": req.amount,
                "rejected_by": str(user.id),
                "reason_code": data.reason_code,
                "requested_by": str(req.requested_by),
            },
        )
        return await self.detail_out(req, fund, ctx)

    # ------------------------------------------------------------------ payout
    async def mark_paid(
        self,
        expense_id: uuid.UUID,
        user: User,
        data: MarkPaidIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ExpenseDetailOut:
        """UC-08-07: the treasurer transferred the money himself; T7 + hold consumed."""
        req, fund, ctx = await self._load(expense_id, user.id, lock=True)
        ctx.require("fund.expense.pay")
        if req.status != "approved":
            raise AppError(
                409,
                "EXPENSE_NOT_APPROVED",
                "Phiếu chưa được duyệt hoặc đã chi.",
                {"status": req.status},
            )
        if data.receipt_media_id is None:  # BR-08-28
            raise AppError(422, "EXPENSE_RECEIPT_REQUIRED", "Cần đính kèm biên lai chuyển khoản.")
        if data.amount is not None and data.amount != req.amount:  # A3
            raise AppError(
                422,
                "EXPENSE_PAID_AMOUNT_MISMATCH",
                "Số tiền thực chi phải bằng số tiền đã duyệt.",
                {"approved": req.amount, "paid": data.amount},
            )
        now = utcnow()
        paid_at = data.paid_at or now
        if paid_at > now + timedelta(minutes=5):
            raise validation_error("paid_at", "Thời điểm chi không được ở tương lai.")
        ch = await step_up.consume(
            user, f"expense.pay:{req.id}", step_up_token, {"expense_request_id": req.id}
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        fund = await self.ledger.lock(fund)
        hold: FundHold | None = await self.ledger.active_hold(expense_request_id=req.id)
        if hold is None and req.session_id is not None:
            hold = await self.ledger.active_hold(session_id=req.session_id)  # A1
        room = self.ledger.available(fund) + (hold.amount if hold else 0)
        if req.amount > room:  # BR-08-26
            raise insufficient(room, req.amount)
        txn = None
        if data.bank_transaction_id is not None:  # A2: debit notice already received
            txn = await self.db.scalar(
                select(BankTransaction)
                .where(
                    BankTransaction.id == data.bank_transaction_id,
                    BankTransaction.fund_id == fund.id,
                )
                .with_for_update()
            )
            if txn is None:
                raise AppError(404, "BANK_TXN_NOT_FOUND", "Không tìm thấy giao dịch ngân hàng.")
            if txn.match_status != "unmatched":
                raise AppError(
                    409, "BANK_TXN_ALREADY_MATCHED", "Giao dịch ngân hàng đã được đối soát."
                )
            if txn.direction != "out" or txn.amount != -req.amount:
                raise AppError(
                    422,
                    "BANK_TXN_AMOUNT_MISMATCH",
                    "Giao dịch ngân hàng không khớp số tiền phiếu chi.",
                    {"expected": -req.amount, "actual": txn.amount},
                )
        entry = await self.ledger.post(
            fund,
            "expense_payout",
            [
                (await self.ledger.account(fund.id, "expense", None, req.category), req.amount),
                (await self.ledger.bank(fund.id), -req.amount),
            ],
            ref_type="expense_request",
            ref_id=req.id,
            memo=f"#{req.code} · {req.title}",
            actor_id=user.id,
            occurred_at=paid_at,
        )
        if hold is not None:
            await self.ledger.close_hold(fund, hold, "consumed")
        req.status, req.paid_at, req.paid_by = "paid", paid_at, user.id
        req.paid_entry_id, req.payout_receipt_media_id = entry.id, data.receipt_media_id
        if txn is not None:
            txn.match_status, txn.entry_id, txn.assigned_by = "matched", entry.id, user.id
            txn.processed_at = txn.processed_at or now
        await self.db.flush()
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "expense.pay",
            "expense_request",
            req.id,
            {"status": "approved"},
            {
                "status": "paid",
                "amount": req.amount,
                "entry_id": entry.id,
                "hold_id": hold.id if hold else None,
                "bank_transaction_id": txn.id if txn else None,
                "receipt_media_id": data.receipt_media_id,
            },
        )
        approvers = (await self._approvals([req.id])).get(req.id, [])
        publish(
            self.db,
            "expense.paid",
            "fund",
            fund.id,
            {
                "expense_request_id": str(req.id),
                "code": req.code,
                "amount": req.amount,
                "requested_by": str(req.requested_by),
                "approver_ids": [str(a.approver_id) for a in approvers],
                "entry_id": str(entry.id),
            },
        )
        publish(
            self.db,
            "fund.balance_changed",
            "fund",
            fund.id,
            {"balance": fund.balance_cache, "held": fund.held_cache},
        )
        return await self.detail_out(req, fund, ctx)
