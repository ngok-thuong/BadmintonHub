"""Text filter (F09 BR-09-20): Vietnamese banned words with and without diacritics, plus phone
numbers / unknown links in ``public`` posts (EC-06). Score ≥ 0,9 blocks (CONTENT_BLOCKED with
the offending spans); 0,5–0,9 publishes and queues an ``auto`` report for the chairman."""

import re
import unicodedata
from dataclasses import dataclass, field

from app.core.errors import AppError

BLOCK = 0.9
REVIEW = 0.5

# Kept short on purpose: the high-severity insults and slurs that never belong on a club feed.
# Matched on whole words of the accent-stripped, lower-cased text.
_BANNED = (
    "dit me",
    "dit con me",
    "dit cu",
    "du ma",
    "du me",
    "dcm",
    "dmm",
    "dkm",
    "lon me",
    "cai lon",
    "con cac",
    "cac dai",
    "oc cho",
    "do cho",
    "thang cho de",
    "vai lon",
    "vcl",
    "vkl",
    "clgt",
)
_BANNED_RE = re.compile(r"\b(" + "|".join(re.escape(w) for w in _BANNED) + r")\b")
_PHONE_RE = re.compile(r"(?<!\d)(?:\+?84|0)(?:[\s.\-]?\d){8,10}(?!\d)")
_LINK_RE = re.compile(r"\b(?:https?://|www\.)\S+|\b\S+\.(?:com|net|vn|xyz|top|info)\b", re.I)
_OWN_DOMAINS = ("smashclub.app",)


def fold(text: str) -> str:
    """Lower-case, strip diacritics (đ → d); one output char per input char so spans map
    back onto the original text."""
    out = []
    for ch in text.lower():
        if ch == "đ":
            out.append("d")
            continue
        base = unicodedata.normalize("NFD", ch)[0]
        out.append(base if len(base) == 1 else ch)
    return "".join(out)


@dataclass
class Verdict:
    score: float = 0.0
    spans: list[tuple[int, int]] = field(default_factory=list)
    labels: list[str] = field(default_factory=list)

    @property
    def blocked(self) -> bool:
        return self.score >= BLOCK

    @property
    def review(self) -> bool:
        return REVIEW <= self.score < BLOCK


def check(text: str | None, *, public: bool = False) -> Verdict:
    v = Verdict()
    if not text:
        return v
    folded = fold(text)
    for m in _BANNED_RE.finditer(folded):
        v.spans.append((m.start(), m.end()))
    if v.spans:
        v.score, v.labels = 0.95, ["profanity"]
        return v
    if public:
        hits = [m for m in _PHONE_RE.finditer(text)]
        links = [
            m for m in _LINK_RE.finditer(text) if not any(d in m.group(0) for d in _OWN_DOMAINS)
        ]
        if hits:
            v.labels.append("phone")
        if links:
            v.labels.append("link")
        if hits or links:
            v.score = 0.6
            v.spans = [(m.start(), m.end()) for m in [*hits, *links]]
    return v


def blocked_error(v: Verdict) -> AppError:
    return AppError(
        422,
        "CONTENT_BLOCKED",
        "Nội dung có từ ngữ không phù hợp. Hãy sửa lại trước khi đăng.",
        {"spans": [{"start": a, "end": b} for a, b in v.spans]},
    )


def ensure_allowed(text: str | None, *, public: bool = False) -> Verdict:
    v = check(text, public=public)
    if v.blocked:
        raise blocked_error(v)
    return v
