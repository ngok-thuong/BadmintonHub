"""Single source for text enums (ERD §10): used by Literal types, CHECK constraints and
schemas so code and DB cannot drift (DATABASE.md §2)."""

from typing import Literal, get_args

UserStatus = Literal["active", "suspended", "deleted"]
IdentityProvider = Literal["phone", "google", "apple", "facebook"]
Platform = Literal["ios", "android", "web"]
OtpChannel = Literal["sms", "zalo"]
# link_account: OTP proving ownership of an existing account's phone before a social
# identity is attached to it (BR-01-10 row 4).
OtpPurpose = Literal["login", "link_phone", "link_account", "step_up"]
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
