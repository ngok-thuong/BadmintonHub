"""Notification catalogue (F11 §8.1): category, priority, route, collapse key, Vietnamese text.

Pure data + rendering, no I/O. Text is rendered once, server side, at creation time (BR-11-29);
money is formatted ``120.000 ₫`` (BR-11-13). Only the P0 types that existing outbox events can
drive are listed (see ``mapping.py``); F07, F09 and F12 types are out of Sprint 6.
"""

import re
from dataclasses import dataclass, field
from typing import Any

# F11 §6.3: deep-link routes the app accepts (BR-11-26); ``:param`` segments are UUIDs / codes.
ROUTE_WHITELIST: tuple[str, ...] = (
    "/home",
    "/sessions/:id",
    "/s/:code",
    "/sessions/:id/invite",
    "/matches/:id/live",
    "/clubs",
    "/clubs/:id",
    "/clubs/:id/members",
    "/clubs/:id/feed",
    "/posts/:id",
    "/clubs/:id/leaderboard",
    "/clubs/:id/fund",
    "/clubs/:id/fund/topup",
    "/clubs/:id/fund/approvals",
    "/clubs/:id/members/:mid/grace",
    "/clubs/:id/audit/:aid",
    "/clubs/:id/upgrade",
    "/c/:code",
    "/venues/:id",
    "/players/:id",
    "/me",
    "/me/settings",
    "/me/bookings",
    "/clubs/:id/reports",
    "/notifications",
)

_ROUTE_RES = [re.compile("^" + re.sub(r":\w+", r"[^/]+", r) + "$") for r in ROUTE_WHITELIST]


def route_allowed(route: str) -> bool:
    return any(rx.match(route) for rx in _ROUTE_RES)


def vnd(amount: int) -> str:
    """65000 -> ``65.000 ₫``."""
    return f"{amount:,}".replace(",", ".") + " ₫"


@dataclass(frozen=True)
class Action:
    id: str
    label: str
    style: str = "primary"

    def as_dict(self) -> dict[str, str]:
        return {"id": self.id, "label": self.label, "style": self.style}


@dataclass(frozen=True)
class TypeSpec:
    category: str
    priority: str
    title: str
    body: str
    route: str  # may contain {placeholders} filled from the params
    query: dict[str, str] = field(default_factory=dict)
    collapse: str | None = None
    actions: tuple[Action, ...] = ()


_T = TypeSpec
_APPROVE = (Action("reject", "Từ chối", "ghost"), Action("approve", "Duyệt vào CLB"))
_INVITE = (Action("decline", "Bỏ qua", "ghost"), Action("accept", "Chấp nhận"))

CATALOG: dict[str, TypeSpec] = {
    # --- F01 system (security_* always push, BR-11-09)
    "security_new_login": _T(
        "system",
        "high",
        "Đăng nhập trên thiết bị mới",
        "Tài khoản của bạn vừa đăng nhập trên thiết bị khác. Nếu không phải bạn, hãy kiểm tra.",
        "/me/settings",
        collapse="security:login",
    ),
    "security_logout_all": _T(
        "system",
        "high",
        "Đã đăng xuất mọi thiết bị",
        "Mọi phiên đăng nhập của bạn đã bị đăng xuất.",
        "/me/settings",
    ),
    # --- F03 club
    "join_request": _T(
        "club",
        "normal",
        "Yêu cầu tham gia CLB",
        "{actor} xin vào {club}",
        "/clubs/{club_id}/members",
        {"tab": "requests", "focus": "{request_id}"},
        "join_request:{request_id}",
        _APPROVE,
    ),
    "join_request_approved": _T(
        "club", "normal", "Đã được duyệt", "Bạn đã được duyệt vào {club}.", "/clubs/{club_id}"
    ),
    "join_request_rejected": _T(
        "club",
        "normal",
        "Yêu cầu bị từ chối",
        "{club} đã từ chối yêu cầu tham gia của bạn.",
        "/clubs",
    ),
    "club_invitation": _T(
        "club",
        "normal",
        "Lời mời vào CLB",
        "{actor} mời bạn vào {club}",
        "/clubs",
        collapse="club_invite:{invitation_id}",
        actions=_INVITE,
    ),
    "club_invitation_accepted": _T(
        "club",
        "low",
        "Lời mời được chấp nhận",
        "{actor} đã vào {club} theo lời mời của bạn.",
        "/clubs/{club_id}/members",
    ),
    "member_left": _T(
        "club", "low", "Thành viên rời CLB", "{actor} đã rời {club}.", "/clubs/{club_id}/members"
    ),
    "member_removed": _T(
        "club", "normal", "Bạn đã rời khỏi CLB", "Bạn không còn là thành viên của {club}.", "/clubs"
    ),
    "role_granted": _T(
        "club", "normal", "Vai trò mới", "Bạn là {role} của {club}.", "/clubs/{club_id}"
    ),
    # --- F05 session
    "session_created": _T(
        "session",
        "normal",
        "Buổi giao lưu mới",
        '{club} vừa mở buổi "{title}" lúc {when}.',
        "/sessions/{session_id}",
        collapse="session:{session_id}:new",
    ),
    "session_last_slot": _T(
        "session",
        "normal",
        "Còn 1 slot cuối",
        "{title} · {when} còn 1 slot cuối.",
        "/sessions/{session_id}",
        collapse="session:{session_id}:slots",
    ),
    "session_updated": _T(
        "session",
        "normal",
        "Buổi giao lưu thay đổi",
        '"{title}" đã đổi giờ hoặc sân. Xem lại chi tiết buổi ({when}).',
        "/sessions/{session_id}",
        collapse="session:{session_id}:update",
    ),
    "booking_confirmed": _T(
        "session",
        "normal",
        "Đã đặt sân",
        "Đã đặt {courts} · {time} · {day} tại {venue}.",
        "/me/bookings",
        collapse="booking:{group_id}",
    ),
    "booking_hold_expired": _T(
        "session",
        "normal",
        "Hết giữ chỗ",
        "Đã hết giữ chỗ {courts} · {time} · {day} tại {venue}.",
        "/venues/{venue_id}",
        collapse="booking:{group_id}",
    ),
    # --- F09 feed (F09 §8, category social)
    "post_tagged": _T(
        "social",
        "normal",
        "Bạn được gắn trong bài",
        "{actor} nhắc bạn trong một bài viết.",
        "/posts/{post_id}",
    ),
    "post_mentioned": _T(
        "social",
        "normal",
        "Bạn được nhắc tên",
        "{actor} nhắc bạn trong một bài viết.",
        "/posts/{post_id}",
    ),
    "comment_mentioned": _T(
        "social",
        "normal",
        "Bạn được nhắc tên",
        "{actor} nhắc bạn trong một bình luận.",
        "/posts/{post_id}",
    ),
    "club_announcement": _T(
        "social",
        "high",
        "Thông báo từ {club}",
        "{actor}: {excerpt}",
        "/posts/{post_id}",
    ),
    "post_reacted": _T(
        "social",
        "low",
        "Cảm xúc mới",
        "{who} thả cảm xúc bài của bạn.",
        "/posts/{post_id}",
        collapse="post:{post_id}:reacted",
    ),
    "post_commented": _T(
        "social",
        "normal",
        "Bình luận mới",
        "{actor} đã bình luận: {excerpt}",
        "/posts/{post_id}",
        collapse="post:{post_id}:commented",
    ),
    "comment_replied": _T(
        "social",
        "normal",
        "Trả lời mới",
        "{actor} đã trả lời bạn: {excerpt}",
        "/posts/{post_id}",
    ),
    "media_ready": _T(
        "social",
        "normal",
        "Video đã sẵn sàng",
        "Video trong bài của bạn đã đăng xong.",
        "/posts/{post_id}",
    ),
    "media_failed": _T(
        "social",
        "high",
        "Video chưa đăng được",
        "Video chưa đăng được: {reason}.",
        "/posts/{post_id}",
    ),
    "post_hidden": _T(
        "social",
        "high",
        "Bài viết đã bị ẩn",
        "Bài của bạn đã bị ẩn: {reason}.",
        "/posts/{post_id}",
    ),
    "post_pinned": _T(
        "social",
        "normal",
        "Bài được ghim",
        "{actor} đã ghim bài của bạn.",
        "/posts/{post_id}",
    ),
    "report_received": _T(
        "club",
        "normal",
        "Báo cáo mới",
        "Có 1 báo cáo mới trên Bảng tin {club}.",
        "/clubs/{club_id}/reports",
        collapse="club:{club_id}:reports",
    ),
    "session_cancelled": _T(
        "session",
        "high",
        "Buổi giao lưu đã huỷ",
        '"{title}" ({when}) đã bị huỷ.{reason}',
        "/sessions/{session_id}",
    ),
    "session_reminder": _T(
        "session",
        "high",
        "Sắp tới giờ chơi",
        '"{title}" bắt đầu lúc {when}{venue}.',
        "/sessions/{session_id}",
        collapse="session:{session_id}:remind",
    ),
    "guest_registration_pending": _T(
        "session",
        "normal",
        "Khách chờ duyệt",
        '{actor} xin đánh vãng lai buổi "{title}" ({when}).',
        "/sessions/{session_id}",
        {"tab": "roster", "focus": "{registration_id}"},
        "guest:{registration_id}",
        (Action("reject", "Từ chối", "ghost"), Action("approve", "Duyệt")),
    ),
    "guest_registration_approved": _T(
        "session",
        "normal",
        "Đã được duyệt vào buổi",
        'Bạn đã được duyệt vào "{title}" ({when}){outcome}.',
        "/sessions/{session_id}",
    ),
    "guest_registration_rejected": _T(
        "session",
        "normal",
        "Không được duyệt vào buổi",
        'Yêu cầu tham gia "{title}" ({when}) của bạn không được duyệt.',
        "/sessions/{session_id}",
    ),
    "waitlist_promoted": _T(
        "session",
        "high",
        "Bạn đã có slot",
        'Có người huỷ, bạn đã được lên slot #{slot_no} của "{title}" ({when}).',
        "/sessions/{session_id}",
    ),
    "registration_via_invite": _T(
        "session",
        "low",
        "Đăng ký qua mã mời",
        '{actor} đã đăng ký slot #{slot_no} qua mã mời của buổi "{title}".',
        "/sessions/{session_id}/invite",
        collapse="invite:{invite_id}:uses",
    ),
    # --- F06 match
    "match_scheduled": _T(
        "match",
        "normal",
        "Bạn được ghép cặp",
        'Bạn có một trận ở buổi "{title}".',
        "/sessions/{session_id}",
        collapse="session:{session_id}:pairing",
    ),
    "match_confirm_request": _T(
        "match",
        "high",
        "Xác nhận kết quả trận",
        "Trận đã kết thúc. Hãy xác nhận tỉ số {score}.",
        "/matches/{match_id}/live",
        {"sheet": "confirm"},
        "match:{match_id}:confirm",
        (Action("confirm", "Xác nhận"),),
    ),
    "match_disputed": _T(
        "match",
        "normal",
        "Kết quả bị khiếu nại",
        "Một đội đã khiếu nại kết quả trận của bạn.",
        "/matches/{match_id}/live",
    ),
    "match_voided": _T(
        "match",
        "normal",
        "Kết quả trận bị huỷ",
        "Kết quả trận đã bị huỷ{elo}.",
        "/matches/{match_id}/live",
    ),
    "match_rating_updated": _T(
        "match",
        "normal",
        "{delta} Elo",
        "{result}Elo mới {after} · {tier}.",
        "/matches/{match_id}/live",
        collapse="match:{match_id}:elo",
    ),
    "tier_promoted": _T(
        "match", "normal", "Lên hạng {tier_to}", "Chúc mừng, bạn đã lên hạng {tier_to}.", "/me"
    ),
    "tier_demoted": _T("match", "low", "Xuống hạng {tier_to}", "Bạn đang ở hạng {tier_to}.", "/me"),
    "elo_adjusted": _T(
        "match",
        "normal",
        "Elo được điều chỉnh",
        "Ban chuyên môn đã điều chỉnh Elo của bạn ({delta}). Elo mới {after}.",
        "/me",
    ),
    # --- F08 fund
    "dues_charged": _T(
        "fund",
        "normal",
        "Quỹ tháng {period}",
        "Quỹ tháng {amount}, hạn {due}.",
        "/clubs/{club_id}/fund",
        collapse="dues:{period}",
    ),
    "dues_reminder": _T(
        "fund",
        "normal",
        "Nhắc đóng quỹ",
        "Bạn còn nợ {debt} ở {club}.",
        "/clubs/{club_id}/fund/topup",
        collapse="debt:{club_id}",
    ),
    "session_fee_charged": _T(
        "fund",
        "normal",
        "Phí buổi giao lưu",
        'Bạn cần thanh toán {amount} cho buổi "{title}".',
        "/clubs/{club_id}/fund",
        collapse="session:{session_id}:fee",
    ),
    "topup_received": _T(
        "fund",
        "high",
        "Đã nhận tiền nạp quỹ",
        "Quỹ {club} đã nhận {amount} từ bạn.",
        "/clubs/{club_id}/fund",
        collapse="topup:{intent_id}",
    ),
    "topup_mismatch": _T(
        "fund",
        "normal",
        "Số tiền chuyển khác yêu cầu",
        "Quỹ {club} nhận {amount}, khác với số tiền yêu cầu.",
        "/clubs/{club_id}/fund",
    ),
    "bank_txn_unmatched": _T(
        "fund",
        "normal",
        "Có tiền về chưa khớp mã",
        "{club} có giao dịch {amount} chưa khớp mã nạp, cần xác nhận thủ công.",
        "/clubs/{club_id}/fund",
        collapse="fund:{fund_id}:unmatched",
    ),
    "expense_approval_request": _T(
        "fund",
        "normal",
        "Phiếu chi chờ duyệt",
        "{actor} tạo phiếu chi #{code} {amount}.",
        "/clubs/{club_id}/fund/approvals",
        collapse="expense:{expense_id}",
    ),
    "expense_approved": _T(
        "fund",
        "normal",
        "Phiếu chi đã được duyệt",
        "Phiếu chi #{code} {amount} đã được duyệt.",
        "/clubs/{club_id}/fund/approvals",
        collapse="expense:{expense_id}",
    ),
    "expense_rejected": _T(
        "fund",
        "normal",
        "Phiếu chi bị từ chối",
        "Phiếu chi #{code} {amount} đã bị từ chối.",
        "/clubs/{club_id}/fund/approvals",
        collapse="expense:{expense_id}",
    ),
    "expense_paid": _T(
        "fund",
        "normal",
        "Phiếu chi đã chi",
        "Phiếu chi #{code} {amount} đã được ghi chi.",
        "/clubs/{club_id}/fund",
        collapse="expense:{expense_id}",
    ),
    "member_restricted": _T(
        "fund",
        "normal",
        "Quyền bị hạn chế do nợ quỹ",
        "{subject} còn nợ {debt} ở {club} nên bị hạn chế quyền.",
        "/clubs/{club_id}/fund/topup",
    ),
    "grace_granted": _T(
        "fund",
        "normal",
        "Được gia hạn nợ",
        "Khoản nợ {debt} ở {club} được gia hạn đến {due}.",
        "/clubs/{club_id}/fund/topup",
    ),
    "charge_waived": _T(
        "fund",
        "normal",
        "Khoản thu được miễn / giảm",
        "Bạn được miễn / giảm {amount} ở {club}.",
        "/clubs/{club_id}/fund",
    ),
    "refund_issued": _T(
        "fund",
        "normal",
        "Đã hoàn tiền",
        "{club} đã hoàn {amount} cho bạn.",
        "/clubs/{club_id}/fund",
    ),
}


@dataclass(frozen=True)
class Rendered:
    category: str
    priority: str
    title: str
    body: str
    data: dict[str, Any]
    collapse_key: str | None


class _Safe(dict[str, Any]):
    def __missing__(self, key: str) -> str:
        return ""


def render(
    type_: str,
    params: dict[str, Any],
    *,
    club_id: str | None = None,
    actor_id: str | None = None,
    entity: dict[str, str] | None = None,
    priority: str | None = None,
) -> Rendered:
    spec = CATALOG[type_]
    p = _Safe(params)
    route = spec.route.format_map(p)
    data: dict[str, Any] = {"route": route}
    if spec.query:
        data["query"] = {k: v.format_map(p) for k, v in spec.query.items()}
    if entity:
        data["entity"] = entity
    if club_id:
        data["club_id"] = club_id
    if actor_id:
        data["actor_id"] = actor_id
    data["actions"] = [a.as_dict() for a in spec.actions]
    data["priority"] = priority or spec.priority
    return Rendered(
        category=spec.category,
        priority=priority or spec.priority,
        title=spec.title.format_map(p),
        body=spec.body.format_map(p),
        data=data,
        collapse_key=spec.collapse.format_map(p) if spec.collapse else None,
    )
