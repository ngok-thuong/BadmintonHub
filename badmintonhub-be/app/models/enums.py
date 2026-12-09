"""Single source for text enums (ERD §10): used by Literal types, CHECK constraints and
schemas so code and DB cannot drift (DATABASE.md §2)."""

from typing import Literal, get_args

UserStatus = Literal["active", "suspended", "deleted"]
IdentityProvider = Literal["phone", "email", "google", "facebook"]
Platform = Literal["ios", "android", "web"]
OtpChannel = Literal["sms", "zalo", "email"]
PhoneChannel = Literal["sms", "zalo"]
# link_account: OTP proving ownership of an existing account's phone before a social
# identity is attached to it (BR-01-10 row 4). link_email: add an email identity (UC-01-07).
OtpPurpose = Literal["login", "link_phone", "link_email", "link_account", "step_up"]
# pending -> verified | failed (attempts exhausted) | cancelled (a newer code replaced it).
OtpStatus = Literal["pending", "verified", "failed", "cancelled"]
# Email OTP delivery (UC-01-08 step 14); phone codes are sent synchronously ("sent").
OtpDeliveryStatus = Literal["queued", "sent", "delivery_failed"]
EmailSuppressionReason = Literal["hard_bounce", "complaint", "manual"]
ConsentDocument = Literal["terms", "privacy", "location", "marketing"]
Handedness = Literal["right", "left"]
Gender = Literal["male", "female", "other"]
EventType = Literal["MS", "WS", "MD", "WD", "XD"]
TimeSlot = Literal["early", "noon", "evening", "weekend"]
EloVisibility = Literal["public", "club_members", "private"]
InvitePolicy = Literal["anyone", "club_members", "nobody"]
Theme = Literal["light", "system"]
RatingReason = Literal["match", "match_void", "manual_adjust", "season_reset", "self_assessed"]
ClubChoice = Literal["code", "suggestion", "create", "skip"]

USER_STATUSES = get_args(UserStatus)
IDENTITY_PROVIDERS = get_args(IdentityProvider)
PLATFORMS = get_args(Platform)
OTP_CHANNELS = get_args(OtpChannel)
OTP_PURPOSES = get_args(OtpPurpose)
OTP_STATUSES = get_args(OtpStatus)
OTP_DELIVERY_STATUSES = get_args(OtpDeliveryStatus)
EMAIL_SUPPRESSION_REASONS = get_args(EmailSuppressionReason)
CONSENT_DOCUMENTS = get_args(ConsentDocument)
HANDEDNESS = get_args(Handedness)
GENDERS = get_args(Gender)
EVENT_TYPES = get_args(EventType)
TIME_SLOTS = get_args(TimeSlot)
ELO_VISIBILITIES = get_args(EloVisibility)
INVITE_POLICIES = get_args(InvitePolicy)
THEMES = get_args(Theme)
RATING_REASONS = get_args(RatingReason)

# BR-01-17: the four self-assessment levels.
SELF_ASSESSED_RATINGS = (1000, 1200, 1350, 1500)


def check_in(column: str, values: tuple[str, ...]) -> str:
    quoted = ", ".join(f"'{v}'" for v in values)
    return f"{column} IN ({quoted})"


# --- clubs / rbac / sessions / invites (ERD §4, §6, §9) ---------------------------------
ClubRole = Literal["chairman", "treasurer", "pro_committee", "member"]
JoinMode = Literal["open", "approval", "invite_only"]
MemberStatus = Literal["active", "left", "removed", "banned"]
Standing = Literal["good", "restricted"]
JoinRequestStatus = Literal["pending", "approved", "rejected", "withdrawn", "expired"]
ClubInvitationStatus = Literal["pending", "accepted", "declined", "expired"]
Audience = Literal["club_members", "members_and_guests", "public"]
SessionStatus = Literal[
    "draft", "open", "full", "closed", "ongoing", "finished", "settled", "cancelled"
]
CostSplit = Literal["equal_checked_in", "equal_registered", "fixed"]
RegistrationStatus = Literal[
    "pending_approval", "registered", "waitlisted", "checked_in", "no_show", "cancelled"
]
RegistrationSource = Literal["manual", "invite", "search", "admin"]
CheckInMethod = Literal["qr", "geo", "manual"]
ExpenseCategory = Literal["court", "shuttle", "water", "other"]
InviteTarget = Literal["session", "club"]
InviteResult = Literal[
    "scanned",
    "registered",
    "waitlisted",
    "requested",
    "joined",
    "already_member",
    "rejected_elo",
    "rejected_debt",
    "rejected_full",
    "expired",
    "revoked",
]
AuditAuthMethod = Literal["biometric+otp", "biometric", "otp", "system", "none"]
CourtSurface = Literal["pvc", "wood", "other"]

CLUB_ROLES = get_args(ClubRole)
ADMIN_ROLES = ("chairman", "treasurer", "pro_committee")
JOIN_MODES = get_args(JoinMode)
MEMBER_STATUSES = get_args(MemberStatus)
STANDINGS = get_args(Standing)
JOIN_REQUEST_STATUSES = get_args(JoinRequestStatus)
CLUB_INVITATION_STATUSES = get_args(ClubInvitationStatus)
AUDIENCES = get_args(Audience)
SESSION_STATUSES = get_args(SessionStatus)
COST_SPLITS = get_args(CostSplit)
REGISTRATION_STATUSES = get_args(RegistrationStatus)
REGISTRATION_SOURCES = get_args(RegistrationSource)
CHECK_IN_METHODS = get_args(CheckInMethod)
EXPENSE_CATEGORIES = get_args(ExpenseCategory)
INVITE_TARGETS = get_args(InviteTarget)
INVITE_RESULTS = get_args(InviteResult)
AUDIT_AUTH_METHODS = get_args(AuditAuthMethod)
COURT_SURFACES = get_args(CourtSurface)
VenueStatus = Literal["active", "closed"]
VENUE_STATUSES = get_args(VenueStatus)
BookingStatus = Literal["held", "confirmed", "cancelled", "expired"]
BOOKING_STATUSES = get_args(BookingStatus)
CourtHoldStatus = Literal["active", "ended"]
COURT_HOLD_STATUSES = get_args(CourtHoldStatus)

# --- fund (ERD §8, F08 §5) --------------------------------------------------------------
LedgerAccountType = Literal[
    "bank",
    "member_receivable",
    "member_credit",
    "expense",
    "income_dues",
    "income_session",
    "income_other",
    "subsidy",
    "equity",
]
JournalKind = Literal[
    "opening_balance",
    "topup",
    "dues_charge",
    "session_charge",
    "expense_payout",
    "refund",
    "waiver",
    "credit_apply",
    "guarantee_transfer",
    "write_off",
    "reversal",
    "adjust",
]
ChargeKind = Literal["monthly_dues", "session_fee", "session_penalty", "other"]
ChargeStatus = Literal["open", "partially_paid", "paid", "waived", "written_off"]
GraceStatus = Literal["active", "settled", "expired_guarantor_charged", "cancelled"]
PaymentIntentStatus = Literal["pending", "paid", "expired", "cancelled", "mismatch"]
MatchStatus = Literal["matched", "unmatched", "manual", "ignored"]
TxnDirection = Literal["in", "out"]
ExpenseStatus = Literal["draft", "pending", "approved", "rejected", "cancelled", "paid"]
PayoutMode = Literal["direct_payee", "reimburse"]
ApprovalDecision = Literal["approve", "reject"]
HoldStatus = Literal["active", "released", "consumed"]
RejectReason = Literal["missing_receipt", "amount_mismatch", "not_agreed", "other"]

LEDGER_ACCOUNT_TYPES = get_args(LedgerAccountType)
JOURNAL_KINDS = get_args(JournalKind)
CHARGE_KINDS = get_args(ChargeKind)
CHARGE_STATUSES = get_args(ChargeStatus)
OPEN_CHARGE_STATUSES = ("open", "partially_paid")
GRACE_STATUSES = get_args(GraceStatus)
PAYMENT_INTENT_STATUSES = get_args(PaymentIntentStatus)
MATCH_STATUSES = get_args(MatchStatus)
TXN_DIRECTIONS = get_args(TxnDirection)
EXPENSE_STATUSES = get_args(ExpenseStatus)
PAYOUT_MODES = get_args(PayoutMode)
APPROVAL_DECISIONS = get_args(ApprovalDecision)
HOLD_STATUSES = get_args(HoldStatus)
REJECT_REASONS = get_args(RejectReason)

# --- matches (ERD §7, §10, F06) -----------------------------------------------------------
# ``MatchStatus`` above is the bank-transaction matching state (F08); the match lifecycle is
# ``MatchLifecycle`` so both names stay unambiguous.
MatchLifecycle = Literal["scheduled", "live", "paused", "finished", "confirmed", "disputed", "void"]
Team = Literal["A", "B"]
ServeSide = Literal["left", "right"]
# Client-sent kinds (F06 §7.1) plus the server-derived ``game_end`` / ``match_end`` /
# ``switch_ends`` rows (D-06-06).
ScoreEventKind = Literal[
    "point", "undo", "serve_change", "pause", "resume", "switch_ends", "game_end", "match_end"
]
ClientEventKind = Literal["point", "undo", "serve_change", "pause", "resume"]
MatchEndReason = Literal["completed", "retired", "walkover", "cancelled"]
ConfirmMethod = Literal["tap", "qr"]
ConfirmDecision = Literal["confirm", "dispute"]
LeaderboardPeriod = Literal["month", "season", "all"]

MATCH_LIFECYCLE_STATUSES = get_args(MatchLifecycle)
TEAMS = get_args(Team)
SERVE_SIDES = get_args(ServeSide)
SCORE_EVENT_KINDS = get_args(ScoreEventKind)
DERIVED_EVENT_KINDS = ("switch_ends", "game_end", "match_end")
MATCH_END_REASONS = get_args(MatchEndReason)
CONFIRM_METHODS = get_args(ConfirmMethod)
CONFIRM_DECISIONS = get_args(ConfirmDecision)

# --- notifications (ERD §9, F11) ------------------------------------------------------------
NotificationCategory = Literal["session", "match", "fund", "club", "social", "system"]
NotificationPriority = Literal["high", "normal", "low"]
NotificationActionState = Literal["pending", "done", "expired"]

NOTIFICATION_CATEGORIES = get_args(NotificationCategory)
NOTIFICATION_PRIORITIES = get_args(NotificationPriority)
NOTIFICATION_ACTION_STATES = get_args(NotificationActionState)

# --- feed & media (ERD §9, F09) -----------------------------------------------------------
PostType = Literal["moment", "announcement", "find_partner", "qa"]
PostStatus = Literal["published", "hidden", "deleted"]
PostVisibility = Literal["club", "public"]
MediaKind = Literal["image", "video"]
# ``avatar``: F02 profile picture (UC-02-02) through the same upload pipeline (D-09-03).
MediaPurpose = Literal["post", "avatar"]
MediaStatus = Literal["uploading", "processing", "ready", "failed"]
CommentStatus = Literal["published", "hidden"]
ReactionTarget = Literal["post", "comment"]
ReactionKind = Literal["like", "fire", "shuttle", "haha"]
ReportTarget = Literal["user", "post", "comment", "club", "fund_entry"]
# UC-09-07 step 1 + ``auto`` (BR-09-20 grey zone, raised by the content filter).
ReportReason = Literal[
    "spam", "harassment", "sensitive", "violence", "misinformation", "other", "auto"
]
ReportStatus = Literal["open", "reviewed", "actioned", "dismissed"]

POST_TYPES = get_args(PostType)
POST_STATUSES = get_args(PostStatus)
POST_VISIBILITIES = get_args(PostVisibility)
MEDIA_KINDS = get_args(MediaKind)
MEDIA_PURPOSES = get_args(MediaPurpose)
MEDIA_STATUSES = get_args(MediaStatus)
COMMENT_STATUSES = get_args(CommentStatus)
REACTION_TARGETS = get_args(ReactionTarget)
REACTION_KINDS = get_args(ReactionKind)
REPORT_TARGETS = get_args(ReportTarget)
REPORT_REASONS = get_args(ReportReason)
REPORT_STATUSES = get_args(ReportStatus)
