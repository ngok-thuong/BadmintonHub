"""Permission catalogue + default role matrix — single source of truth is
docs/spec/features/F04-roles-audit.md §2.2. ``◐`` (conditional) cells are granted here and the
condition is enforced in the owning service (e.g. "TV: only sessions I created")."""

from dataclasses import dataclass
from typing import Literal

StepUpLevel = Literal["L1", "L2"]

CN, TQ, BCM, TV = "chairman", "treasurer", "pro_committee", "member"
ALL = frozenset({CN, TQ, BCM, TV})


@dataclass(frozen=True)
class Perm:
    key: str
    group: str
    roles: frozenset[str]
    restricted: bool = False  # still allowed while standing = restricted (column HC)
    guest: bool = False  # non-members (column Khách), usually through an invite code
    step_up: StepUpLevel | None = None
    override: str = "×"  # "+", "−", "+ −" or "×" (not overridable)
    conditional: bool = False  # ◐ somewhere: the service checks the extra condition


def _p(
    key: str,
    group: str,
    roles: set[str] | frozenset[str],
    *,
    hc: bool = False,
    guest: bool = False,
    step_up: StepUpLevel | None = None,
    override: str = "×",
    cond: bool = False,
) -> Perm:
    return Perm(key, group, frozenset(roles), hc, guest, step_up, override, cond)


PERMISSIONS: dict[str, Perm] = {
    p.key: p
    for p in [
        # CLB & thành viên (F03)
        _p("club.view_public", "club", ALL, hc=True, guest=True),
        _p("club.view", "club", ALL, hc=True),
        _p("club.update", "club", {CN}, override="+"),
        _p("club.transfer", "club", {CN}, step_up="L2"),
        _p("club.delete", "club", {CN}, step_up="L2"),
        _p("members.view", "club", ALL, hc=True),
        _p("members.view_debt", "club", {CN, TQ, BCM}, override="+"),
        _p("members.invite", "club", {CN, TQ, BCM}, override="+ −"),
        _p("members.approve", "club", {CN, TQ}, override="+ −"),
        _p("members.remove", "club", {CN}, step_up="L1"),
        _p("members.export", "club", {CN, TQ}, step_up="L1", override="+"),
        # Phân quyền & kiểm toán (F04)
        _p("roles.assign", "rbac", {CN}, step_up="L2"),
        _p("roles.scope.update", "rbac", {CN}, step_up="L2"),
        _p("roles.override", "rbac", {CN}, step_up="L1"),
        _p("audit.view", "rbac", {CN, TQ}, override="+"),
        _p("audit.verify", "rbac", {CN}),
        _p("audit.export", "rbac", {CN}, step_up="L1"),
        # Buổi giao lưu (F05) & mời buổi (F10)
        _p("session.view", "session", ALL, hc=True, guest=True, cond=True),
        _p("session.register", "session", ALL, guest=True, override="+ −", cond=True),
        _p("session.create", "session", {CN, BCM}, override="+ −"),
        _p("session.update", "session", ALL, override="+ −", cond=True),  # TV: own sessions
        _p("session.cancel", "session", ALL, override="+ −", cond=True),  # same rule as update
        _p("session.roster.manage", "session", {CN, BCM}, override="+ −"),
        _p("session.invite", "session", ALL, override="+ −", cond=True),  # TV: own sessions
        _p("session.checkin.manage", "session", {CN, BCM}, override="+ −"),
        _p("session.cost.edit", "session", {CN, TQ, BCM}, override="+ −"),
        _p("session.settle", "session", {CN, TQ}, step_up="L1", override="+"),
        # Trận đấu & Elo (F06)
        _p("match.create", "match", {CN, BCM}, override="+ −"),
        _p("match.score", "match", ALL, hc=True, override="+ −", cond=True),
        _p("match.confirm", "match", ALL, hc=True, cond=True),
        _p("match.ranked.play", "match", ALL, hc=True, guest=True, override="−", cond=True),
        _p("match.void", "match", {CN, BCM}, step_up="L1", override="+ −"),
        _p("elo.adjust", "match", {CN, BCM}, step_up="L1", cond=True),
        _p("tournament.manage", "match", {CN, BCM}, cond=True),
        _p("leaderboard.view", "match", ALL, hc=True),
        # Quỹ (F08)
        _p("fund.view", "fund", ALL, hc=True),
        _p("fund.topup", "fund", ALL, hc=True),
        _p("fund.expense.create", "fund", {CN, TQ, BCM}, override="+ −"),
        _p("fund.expense.approve", "fund", {CN, TQ}, step_up="L1", cond=True),
        _p("fund.expense.pay", "fund", {CN, TQ}, step_up="L1"),
        _p("fund.payment.confirm", "fund", {CN, TQ}, step_up="L1"),
        _p("fund.charge.remind", "fund", {CN, TQ}, override="+ −"),
        _p("fund.charge.waive", "fund", {CN}, step_up="L2"),
        _p("fund.grace.grant", "fund", {CN}, step_up="L2"),
        _p("fund.refund", "fund", {CN, TQ}, step_up="L1"),
        _p("fund.report.export", "fund", {CN, TQ}, override="+"),
        _p("fund.policy.update", "fund", {CN}, step_up="L2"),
        _p("fund.account.update", "fund", {CN}, step_up="L2"),
        _p("fund.entry.reverse", "fund", {CN, TQ}, step_up="L1"),
        # Sân, bảng tin, gói (F07, F09, F12)
        _p("booking.create", "venue", {CN, BCM}, override="+ −"),
        _p("booking.peak_hold", "venue", ALL, override="−", cond=True),
        _p("venue.hold.manage", "venue", {CN}, step_up="L1"),
        _p("feed.view", "feed", ALL, hc=True),
        _p("feed.post", "feed", ALL, hc=True, override="−"),
        _p("feed.comment", "feed", ALL, hc=True, override="−"),
        _p("feed.react", "feed", ALL, hc=True),
        _p("feed.announce", "feed", {CN, BCM}),
        _p("feed.pin", "feed", {CN, BCM}, override="+ −"),
        _p("feed.moderate", "feed", {CN}, override="+"),
        _p("billing.manage", "billing", {CN}),
    ]
}

# BR-04-07 (b): a restricted chairman keeps the club running but loses these until settled.
RESTRICTED_CHAIRMAN_LOSES = frozenset(
    {
        "fund.expense.approve",
        "fund.expense.pay",
        "roles.assign",
        "roles.scope.update",
        "roles.override",
    }
)


def role_permissions(role: str, standing: str = "good") -> frozenset[str]:
    """Effective keys for a role (BR-04-12 order: role → restriction; overrides are P1)."""
    keys = {k for k, p in PERMISSIONS.items() if role in p.roles}
    if standing == "restricted":
        if role == CN:
            keys -= RESTRICTED_CHAIRMAN_LOSES
        else:
            keys = {k for k in keys if PERMISSIONS[k].restricted}
    return frozenset(keys)


def guest_permissions() -> frozenset[str]:
    return frozenset(k for k, p in PERMISSIONS.items() if p.guest)


# BR-04-09: default scope when a role is granted.
DEFAULT_SCOPE: dict[str, dict[str, object]] = {
    TQ: {"approval_limit": 1_000_000, "is_backup": False},
    BCM: {"max_bracket_pairs": 8, "can_adjust_elo": False},
    CN: {},
    TV: {},
}

ROLE_LABELS = {CN: "Chủ nhiệm", TQ: "Thủ quỹ", BCM: "Ban chuyên môn", TV: "Thành viên"}
