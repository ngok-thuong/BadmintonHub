"""Vietnamese mobile numbers (BR-01-02): +84 followed by 9 digits starting with 3/5/7/8/9."""

import re

from app.core.errors import AppError

_VN_MOBILE = re.compile(r"^\+84[35789]\d{8}$")


def phone_invalid() -> AppError:
    return AppError(
        422,
        "PHONE_INVALID",
        "Số điện thoại không hợp lệ. Vui lòng nhập số di động Việt Nam.",
        {"field": "phone_e164"},
    )


def normalize_vn_phone(raw: str) -> str:
    """Accepts ``0912345386``, ``912 345 386``, ``84912345386``, ``+84 912-345-386`` →
    ``+84912345386``. Raises PHONE_INVALID otherwise."""
    s = re.sub(r"[\s\-.()]", "", raw or "")
    if s.startswith("+"):
        if not s.startswith("+84"):
            raise phone_invalid()  # foreign numbers are P2
        digits = s[3:]
    else:
        digits = s
        if digits.startswith("84") and len(digits) == 11:
            digits = digits[2:]
        elif digits.startswith("0") and len(digits) == 10:
            digits = digits[1:]
    if digits.startswith("0") and len(digits) == 10:
        digits = digits[1:]  # "+840912…"
    e164 = f"+84{digits}"
    if not _VN_MOBILE.match(e164):
        raise phone_invalid()
    return e164


def mask_phone(e164: str) -> str:
    """``+84912345386`` → ``+84 912 ••• 386``."""
    if not e164.startswith("+84") or len(e164) != 12:
        return "••• " + e164[-3:]
    d = e164[3:]
    return f"+84 {d[:3]} ••• {d[-3:]}"
