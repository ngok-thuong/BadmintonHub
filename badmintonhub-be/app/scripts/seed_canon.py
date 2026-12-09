"""Demo data that matches ``docs/design/CANON.md`` (DATABASE.md §6), for the Flutter app demo
of J0 → J1 → J4 → J5 → J10.

    uv run python -m app.scripts.seed_canon                  # anchor "hôm nay" = today (VN)
    uv run python -m app.scripts.seed_canon --today 2026-11-19 --tonight 19:30 --check-in

CANON is written for Thursday 19/11/2026. The seed keeps every CANON offset ("hôm qua",
"17/11", "Thứ 7 22/11" …) relative to ``--today`` so tonight's session is really tonight.
Money only goes through ``LedgerService`` / ``ChargeService`` (sổ kép); session holds through
``sync_session_hold``. Outbox events emitted by the services are stamped as published, so the
relay does not turn the seed into a burst of notifications / pushes — the CANON notifications
are written directly instead.

Idempotent: users are get-or-create by email, clubs by slug (an existing club keeps its whole
subtree: members, fund, sessions, matches), notifications by ``dedupe_key``. Re-running never
duplicates rows; to move the anchor date, recreate the database (the ledger is append-only).
"""

import argparse
import asyncio
import importlib.util
import json
import os
import uuid
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta
from decimal import Decimal
from pathlib import Path
from types import ModuleType
from typing import Any

from sqlalchemy import event, select, text
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import Session as OrmSession

from app.core.db import new_id, utcnow
from app.core.security import encrypt_field
from app.models import (
    AuditLog,
    Club,
    ClubFinancePolicy,
    ClubInvitation,
    ClubJoinRequest,
    ClubMember,
    ClubMemberRole,
    ClubSchedule,
    Court,
    ExpenseApproval,
    ExpenseRequest,
    Fund,
    Invite,
    InviteRedemption,
    Match,
    MatchConfirmation,
    MatchGame,
    MatchParticipant,
    Notification,
    OutboxEvent,
    PaymentIntent,
    PlayerProfile,
    PlayerRating,
    RatingEvent,
    Season,
    Session,
    SessionCourt,
    SessionExpense,
    SessionRegistration,
    User,
    UserIdentity,
    UserSettings,
    Venue,
)
from app.services.clubs.membership import MembershipService, slugify
from app.services.fund.bootstrap import create_fund
from app.services.fund.charges import ChargeService
from app.services.fund.funds import account_hash, mask
from app.services.fund.holds import sync_session_hold
from app.services.fund.ledger import LedgerService, period_of
from app.services.identity.password import hash_password
from app.services.notifications.templates import render, vnd
from app.services.rbac.audit import AuditActor
from app.services.sessions.rules import VN_TZ

EMAIL_DOMAIN = "demo.smashclub.app"
DEFAULT_PASSWORD = "SmashClub@2026"
WEBHOOK_PROVIDER = "demo"
DEFAULT_WEBHOOK_SECRET = "smashclub-demo-webhook-secret"
Q7_ACCOUNT_NO = "108822468012"  # CANON VietinBank •••• 8012
WEEKDAY_VN = ("Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ nhật")
DEDUPE_PREFIX = "seed:canon:"


# ------------------------------------------------------------------------------ people
@dataclass(frozen=True)
class Person:
    key: str
    name: str
    rating: int
    games: int = 40
    wins: int = 20
    peak: int | None = None
    display: str | None = None
    area: str = "hcm_q7"


# CANON "CLB chính" table + the other named people. Order = Smashers Q7 member list.
NAMED: tuple[Person, ...] = (
    Person("MH", "Minh Hoàng", 1612, 96, 61, 1630),
    Person("HN", "Hải Nam", 1548, 142, 87, 1571, area="hcm_tan_binh"),
    Person("BP", "Bích Phương", 1486, 88, 52),
    Person("TK", "Tuấn Kiệt", 1420, 64, 38, 1428, display="Kiệt Smash"),
    Person("LN", "Lan Ngọc", 1395, 70, 37),
    Person("MQ", "Minh Quân", 1372, 58, 30),
    Person("VD", "Văn Đức", 1338, 61, 29),
    Person("HoN", "Hoàng Nam", 1305, 44, 21),
    Person("HD", "Hồng Đào", 1262, 39, 17),
    Person("QA", "Lê Quốc Anh", 1240, 35, 14),
    Person("MT", "Lê Mai Trang", 1200, 0, 0),
    Person("TH", "Thu Hà", 1280, 30, 14),
    Person("DT", "Đức Thịnh", 1455, 80, 47, area="hcm_q3"),
    Person("GB", "Gia Bảo", 1290, 22, 11, area="hcm_q4"),
    Person("KL", "Khánh Linh", 1330, 41, 22, area="hcm_binh_thanh"),
    Person("PA", "Phúc An", 1385, 27, 15, area="hcm_q7"),
)

# Extra members so the clubs have their CANON head counts (24, 12, 18, 36, 15, 42, 20, 28).
FILLER_NAMES: tuple[str, ...] = (
    "Anh Thư", "Bảo Ngọc", "Chí Thanh", "Diệu Linh", "Đăng Khoa", "Gia Huy", "Hà My",
    "Hữu Phước", "Kim Ngân", "Minh Trí", "Ngọc Hân", "Nhật Minh", "Phương Uyên", "Quang Huy",
    "Quốc Việt", "Thanh Tâm", "Thảo Vy", "Thiên Ân", "Trung Kiên", "Tú Anh", "Vĩnh Phúc",
    "Xuân Mai", "Yến Nhi", "Bảo Long", "Công Danh", "Duy Khánh", "Hoài An", "Hồng Nhung",
    "Khải Minh", "Lâm Phong", "Mỹ Duyên", "Ngọc Ánh", "Phú Quý", "Quỳnh Như", "Tấn Phát",
    "Thu Trang", "Trọng Nghĩa", "Việt Hoàng", "Bích Ngọc", "Hải Đăng", "Thùy Dung", "Đình Khôi",
)  # fmt: skip


def email_of(name: str) -> str:
    return f"{slugify(name).replace('-', '.')}@{EMAIL_DOMAIN}"


def self_assessed(rating: int) -> int:
    return 1500 if rating >= 1500 else 1350 if rating >= 1300 else 1200


# ------------------------------------------------------------------------------ clock
@dataclass(frozen=True)
class Clock:
    """CANON day 0 = ``today`` (Thursday 19/11/2026 in CANON)."""

    today: date
    tonight: time = time(19, 30)

    def at(self, days: int, hh: int, mm: int = 0) -> datetime:
        d = self.today + timedelta(days=days)
        return datetime.combine(d, time(hh, mm), tzinfo=VN_TZ)

    def day(self, days: int) -> date:
        return self.today + timedelta(days=days)

    @property
    def tonight_start(self) -> datetime:
        return datetime.combine(self.today, self.tonight, tzinfo=VN_TZ)

    def next_weekday(self, weekday: int) -> date:
        """Next ``weekday`` (Mon = 0) strictly after today."""
        ahead = (weekday - self.today.weekday()) % 7 or 7
        return self.today + timedelta(days=ahead)


# ------------------------------------------------------------------------------ report
@dataclass
class SeedReport:
    today: date
    users_created: int = 0
    clubs_created: list[str] = field(default_factory=list)
    clubs_skipped: list[str] = field(default_factory=list)
    notifications_created: int = 0
    ids: dict[str, str] = field(default_factory=dict)

    def as_dict(self) -> dict[str, Any]:
        return {
            "today": self.today.isoformat(),
            "users_created": self.users_created,
            "clubs_created": self.clubs_created,
            "clubs_skipped": self.clubs_skipped,
            "notifications_created": self.notifications_created,
            "ids": self.ids,
        }


# ------------------------------------------------------------------------------ helpers
def _load_venue_migration() -> ModuleType:
    path = Path(__file__).resolve().parents[2] / "alembic" / "versions" / "0005_venues.py"
    spec = importlib.util.spec_from_file_location("_bh_0005_venues", path)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


VENUE_IDS = {
    "tan_phong": uuid.UUID("0193a000-0000-7000-8000-000000000001"),
    "than_son": uuid.UUID("0193a000-0000-7000-8000-000000000002"),
    "rach_mieu": uuid.UUID("0193a000-0000-7000-8000-000000000003"),
    "ky_hoa": uuid.UUID("0193a000-0000-7000-8000-000000000004"),
}


def _mute_outbox(db: AsyncSession) -> None:
    """Service calls publish outbox events (member joined, charge created …); the seed is not
    a real activity stream, so mark them published before they are flushed."""

    def before_flush(session: OrmSession, *_: Any) -> None:
        now = utcnow()
        for obj in session.new:
            if isinstance(obj, OutboxEvent) and obj.published_at is None:
                obj.published_at = now

    event.listen(db.sync_session, "before_flush", before_flush)


class Seeder:
    def __init__(
        self,
        db: AsyncSession,
        clock: Clock,
        *,
        password: str,
        webhook_secret: str,
        check_in: bool,
    ) -> None:
        self.db = db
        self.c = clock
        self.password = password
        self.webhook_secret = webhook_secret
        self.check_in = check_in
        self.report = SeedReport(today=clock.today)
        self.u: dict[str, uuid.UUID] = {}  # person key / filler index -> user id
        self.filler: list[uuid.UUID] = []
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.members = MembershipService(db)

    # ------------------------------------------------------------------ base data
    async def ensure_venues(self) -> None:
        """Migration 0005 seeds the CANON venues; re-create them if they were wiped."""
        mod = _load_venue_migration()
        for (
            vid,
            name,
            addr,
            district,
            lon,
            lat,
            courts,
            regular,
            peak,
            rating,
            reviews,
            ph,
        ) in mod.VENUES:
            if await self.db.get(Venue, uuid.UUID(vid)) is not None:
                continue
            await self.db.execute(
                text(
                    "INSERT INTO venues (id, name, address, district_code, location, open_hours, "
                    "rating_avg, review_count, price_regular, price_peak, is_partner) VALUES "
                    "(CAST(:id AS uuid), :name, :addr, :district, "
                    "ST_SetSRID(ST_MakePoint(:lon, :lat), 4326)::geography, "
                    "CAST(:hours AS jsonb), :rating, :reviews, :regular, :peak, false)"
                ).bindparams(
                    id=vid,
                    name=name,
                    addr=addr,
                    district=district,
                    lon=lon,
                    lat=lat,
                    hours=json.dumps({"daily": ["05:00", "23:00"], "peak": ph}),
                    rating=rating,
                    reviews=reviews,
                    regular=regular,
                    peak=peak,
                )
            )
            for n in range(1, courts + 1):
                self.db.add(Court(venue_id=uuid.UUID(vid), name=f"Sân {n}", surface="pvc"))
        await self.db.flush()

    async def season(self) -> Season:
        s = await self.db.scalar(select(Season).where(Season.is_current.is_(True)))
        if s is None:
            s = Season(
                name=f"Mùa {self.c.today.year}",
                starts_on=date(self.c.today.year, 1, 1),
                ends_on=date(self.c.today.year, 12, 31),
                is_current=True,
            )
            self.db.add(s)
            await self.db.flush()
        return s

    async def court(self, venue: str, name: str) -> uuid.UUID:
        cid = await self.db.scalar(
            select(Court.id).where(Court.venue_id == VENUE_IDS[venue], Court.name == name)
        )
        assert cid is not None, (venue, name)
        return cid

    # ------------------------------------------------------------------ users
    async def user(self, p: Person, season: Season, pw_hash: str) -> uuid.UUID:
        email = email_of(p.name)
        existing = await self.db.scalar(select(User.id).where(User.email == email))
        if existing is not None:
            return existing
        now = utcnow()
        tk = p.key == "TK"
        user = User(
            email=email,
            email_verified_at=now,
            phone_e164="+84912345386" if tk else None,
            full_name=p.name,
            status="active",
            password_hash=pw_hash,
            password_changed_at=now,
        )
        self.db.add(user)
        await self.db.flush()
        self.db.add(
            UserIdentity(
                user_id=user.id,
                provider="email",
                provider_uid=email,
                provider_email=email,
                email_verified=True,
            )
        )
        if tk:
            self.db.add(
                UserIdentity(user_id=user.id, provider="phone", provider_uid="+84912345386")
            )
        rated = p.games > 0
        self.db.add(
            PlayerProfile(
                user_id=user.id,
                full_name=p.name,
                display_name=p.display or p.name,
                birth_date=date(1996, 4, 12) if tk else None,
                gender="female" if p.key in ("BP", "LN", "HD", "MT", "TH", "KL") else "male",
                handedness="right",
                racket="Yonex Astrox 88D Pro" if tk else None,
                events=["MD"] if p.key not in ("BP", "LN", "HD", "MT", "TH", "KL") else ["WD"],
                areas=[p.area],
                time_slots=["evening"],
                self_assessed_rating=self_assessed(p.rating),
                onboarded_at=now,
                onboarding_completed_at=now,
                onboarding_club_choice="code",
            )
        )
        self.db.add(
            UserSettings(user_id=user.id, elo_visibility="public" if tk else "club_members")
        )
        self.db.add(
            PlayerRating(
                user_id=user.id,
                season_id=season.id,
                rating=p.rating,
                peak_rating=max(p.rating, p.peak or p.rating),
                games_played=p.games,
                wins=p.wins,
                provisional_left=0 if rated else 5,
            )
        )
        self.db.add(
            RatingEvent(
                user_id=user.id,
                season_id=season.id,
                rating_before=self_assessed(p.rating),
                rating_after=self_assessed(p.rating),
                delta=0,
                reason="self_assessed",
            )
        )
        await self.db.flush()
        self.report.users_created += 1
        return user.id

    async def users(self, season: Season) -> None:
        pw_hash = await hash_password(self.password)
        for p in NAMED:
            self.u[p.key] = await self.user(p, season, pw_hash)
        for i, name in enumerate(FILLER_NAMES):
            rating = 1120 + (i * 37) % 420
            self.filler.append(
                await self.user(
                    Person(f"F{i}", name, rating, 20 + i % 15, 9 + i % 8), season, pw_hash
                )
            )

    # ------------------------------------------------------------------ clubs
    async def club(
        self,
        name: str,
        slug: str,
        chairman: uuid.UUID,
        *,
        monogram: str,
        join_mode: str = "approval",
        venue: str | None = None,
        monthly_dues: int = 0,
        description: str | None = None,
        created_at: datetime | None = None,
        area: str = "hcm_q7",
    ) -> Club | None:
        """Creates the club (+ policy, fund, chairman); None when the slug already exists."""
        if await self.db.scalar(select(Club.id).where(Club.slug == slug)) is not None:
            self.report.clubs_skipped.append(slug)
            return None
        club = Club(
            name=name,
            slug=slug,
            monogram=monogram,
            description=description,
            area_code=area,
            home_venue_id=VENUE_IDS[venue] if venue else None,
            join_mode=join_mode,
            listed=join_mode != "invite_only",
            monthly_dues=monthly_dues,
            plan="free",
            created_by=chairman,
            created_at=created_at or utcnow(),
        )
        self.db.add(club)
        await self.db.flush()
        self.db.add(ClubFinancePolicy(club_id=club.id))
        await create_fund(self.db, club)
        await self.members.add_member(
            club, chairman, AuditActor(chairman), role="chairman", audit_action="club.create"
        )
        self.report.clubs_created.append(slug)
        return club

    async def add(self, club: Club, user_id: uuid.UUID, role: str = "member") -> ClubMember:
        return await self.members.add_member(
            club, user_id, AuditActor(None, auth_method="system"), role=role
        )

    async def fill(self, club: Club, total: int, *, start: int = 0) -> None:
        """Adds filler members until the club has ``total`` active members."""
        have = len(
            (
                await self.db.scalars(
                    select(ClubMember.id).where(
                        ClubMember.club_id == club.id, ClubMember.status == "active"
                    )
                )
            ).all()
        )
        i = start
        while have < total:
            uid = self.filler[i % len(self.filler)]
            i += 1
            if await self.members.member(club.id, uid) is not None:
                continue
            await self.add(club, uid)
            have += 1

    def schedule(
        self, club: Club, weekdays: tuple[int, ...], start: time, end: time, venue: str | None
    ) -> None:
        for wd in weekdays:
            self.db.add(
                ClubSchedule(
                    club_id=club.id,
                    weekday=wd,
                    start_time=start,
                    end_time=end,
                    venue_id=VENUE_IDS[venue] if venue else None,
                )
            )

    def invite(
        self,
        code: str,
        target_type: str,
        target_id: uuid.UUID,
        created_by: uuid.UUID,
        *,
        requires_approval: bool = False,
        audience: str | None = None,
        elo: tuple[int, int] | None = None,
        uses: int = 0,
        scans: int = 0,
        expires_at: datetime | None = None,
        occurrence: date | None = None,
    ) -> Invite:
        inv = Invite(
            code=code,
            target_type=target_type,
            target_id=target_id,
            occurrence_date=occurrence,
            created_by=created_by,
            audience=audience,
            requires_approval=requires_approval,
            elo_min=elo[0] if elo else None,
            elo_max=elo[1] if elo else None,
            uses=uses,
            scans=scans,
            expires_at=expires_at,
        )
        self.db.add(inv)
        return inv

    async def link_bank(
        self, club: Club, *, account_no: str, bank: str, holder: str, prefix: str, opening: int,
        opening_at: datetime, webhook: bool = False,
    ) -> Fund:  # fmt: skip
        fund = await self.ledger.fund_of_club(club.id, lock=True)
        fund.bank_code, fund.account_holder, fund.transfer_prefix = bank, holder, prefix
        fund.account_no_enc, fund.account_no_hash = (
            encrypt_field(account_no),
            account_hash(account_no),
        )
        fund.account_masked, fund.bank_linked_at = mask(account_no), opening_at
        if webhook:
            fund.webhook_provider = WEBHOOK_PROVIDER
            fund.webhook_secret_enc = encrypt_field(self.webhook_secret)
        await self.db.flush()
        if opening:
            await self.ledger.post(
                fund,
                "opening_balance",
                [
                    (await self.ledger.bank(fund.id), opening),
                    (await self.ledger.account(fund.id, "equity"), -opening),
                ],
                ref_type="fund",
                ref_id=fund.id,
                memo="Số dư đầu kỳ",
                occurred_at=opening_at,
            )
            fund.opening_balance_at = opening_at
        await self.db.flush()
        return fund

    # ------------------------------------------------------------------ Smashers Q7
    async def smashers_q7(self, season: Season) -> None:
        c, u = self.c, self.u
        club = await self.club(
            "CLB Smashers Q7",
            "clb-smashers-q7",
            u["MH"],
            monogram="SQ7",
            venue="tan_phong",
            monthly_dues=150_000,
            description="Giao lưu cầu lông Q7 · T3, T5, T7, CN tại Sân Tân Phong",
            created_at=datetime(2024, 3, 1, 9, 0, tzinfo=VN_TZ),
        )
        if club is None:
            return
        roles = {"BP": "pro_committee", "TK": "pro_committee", "LN": "treasurer"}
        for p in NAMED[1:10]:
            await self.add(club, u[p.key], roles.get(p.key, "member"))
        await self.add(club, u["TH"])
        await self.fill(club, 24)
        await self.db.execute(
            text("UPDATE club_members SET joined_at = :t WHERE club_id = :c").bindparams(
                t=datetime(2024, 3, 1, 9, 0, tzinfo=VN_TZ), c=club.id
            )
        )
        # CANON: Lê Quốc Anh owes 350.000 ₫ and is restricted.
        qa = await self.members.member(club.id, u["QA"])
        assert qa is not None
        qa.standing = "restricted"
        # Lan Ngọc's approval limit 2.000.000 ₫ (#AUD-88219: raised from 1.000.000 today 10:24).
        ln = await self.members.member(club.id, u["LN"])
        assert ln is not None
        role = await self.db.scalar(
            select(ClubMemberRole).where(
                ClubMemberRole.club_member_id == ln.id, ClubMemberRole.revoked_at.is_(None)
            )
        )
        assert role is not None
        role.scope = {**(role.scope or {}), "approval_limit": 2_000_000}
        # Written directly (not AuditService.record) so the CANON time is part of the hash
        # the audit_chain trigger computes; audit rows can never be updated afterwards.
        self.db.add(
            AuditLog(
                club_id=club.id,
                actor_id=u["MH"],
                action="limit.change",
                target_type="club_member",
                target_id=ln.id,
                before={"approval_limit": 1_000_000},
                after={"approval_limit": 2_000_000, "reason": "Thủ quỹ duyệt chi tiền sân"},
                auth_method="biometric+otp",
                device="iPhone 15",
                ip="113.161.73.42",
                created_at=c.at(0, 10, 24),
            )
        )
        self.schedule(club, (2, 4, 6, 7), time(19, 30), time(21, 30), "tan_phong")
        mt_req = ClubJoinRequest(
            club_id=club.id,
            user_id=u["MT"],
            message="Em chơi phong trào ở Q7, xin vào CLB ạ.",
            status="pending",
            expires_at=c.at(14, 11, 20),
            created_at=c.at(0, 11, 20),
        )
        self.db.add(mt_req)
        self.invite(
            "Q7SMSH", "club", club.id, u["MH"], requires_approval=True, uses=5, scans=9,
            expires_at=c.at(7, 23, 59),
        )  # fmt: skip
        await self.db.flush()

        # ---- fund: opening balance (1st of last month) so the bank ends at 3.450.000 ₫
        prev = c.day(-c.today.day)  # a day of last month
        fund = await self.link_bank(
            club,
            account_no=Q7_ACCOUNT_NO,
            bank="ICB",
            holder="CLB SMASHERS Q7",
            prefix="SMQ7",
            opening=3_790_000,
            opening_at=datetime.combine(prev.replace(day=1), time(8, 0), tzinfo=VN_TZ),
            webhook=True,
        )
        this_month, prev_month = period_of(c.today), period_of(prev)
        due_this = date(c.today.year, c.today.month, 25)
        due_prev = date(prev.year, prev.month, 25)

        # sessions first (charges / expenses point at them)
        past12 = await self.session(
            club, f"Giao lưu thường kỳ {WEEKDAY_VN[c.day(-7).weekday()]}", "tan_phong",
            ("Sân 3", "Sân 4"), c.at(-7, 19, 30), c.at(-7, 21, 30), created_by=u["BP"],
            status="settled", people=("MH", "HN", "BP", "TK", "LN", "MQ", "VD", "QA"),
            checked_in=True,
        )  # fmt: skip
        yday = await self.session(
            club, f"Giao lưu {WEEKDAY_VN[c.day(-1).weekday()]} · Thần Sơn", "than_son",
            ("Sân 2",), c.at(-1, 19, 0), c.at(-1, 21, 0), created_by=u["BP"], status="settled",
            people=("TK", "MQ", "VD", "HN"), checked_in=True, capacity=4,
        )  # fmt: skip
        start = c.tonight_start
        tonight = await self.session(
            club, f"Giao lưu thường kỳ {WEEKDAY_VN[c.today.weekday()]}", "tan_phong",
            ("Sân 3", "Sân 4"), start, start + timedelta(hours=2), created_by=u["BP"],
            status="open", people=("MH", "HN", "BP", "TK", "LN", "MQ"),
            checked_in=self.check_in, audience="members_and_guests", elo=(1250, 1650),
            closes=start - timedelta(hours=1), subsidy=150_000,
        )  # fmt: skip
        sat_day = c.next_weekday(5)
        sat_start = datetime.combine(sat_day, time(7, 0), tzinfo=VN_TZ)
        saturday = await self.session(
            club, "Giao lưu sáng Thứ 7", "tan_phong", ("Sân 1", "Sân 2"), sat_start,
            sat_start + timedelta(hours=2), created_by=u["BP"], status="open",
            people=("MH", "BP", "HoN"), audience="members_and_guests", elo=(1250, 1650),
        )  # fmt: skip

        # tonight: 8QXK2M, Văn Đức took slot #7 through it at 14:05 (3 scans, 1 registration)
        inv = self.invite(
            "8QXK2M", "session", tonight.id, u["BP"], audience="members_and_guests",
            elo=(1250, 1650), uses=1, scans=3, expires_at=start - timedelta(hours=1),
        )  # fmt: skip
        self.invite(
            "R4TW7N", "session", saturday.id, u["BP"], audience="members_and_guests",
            elo=(1250, 1650), expires_at=sat_start - timedelta(hours=1),
        )  # fmt: skip
        await self.db.flush()
        self.db.add(
            SessionRegistration(
                session_id=tonight.id,
                user_id=u["VD"],
                status="checked_in" if self.check_in else "registered",
                slot_no=7,
                source="invite",
                invite_id=inv.id,
                checked_in_at=utcnow() if self.check_in else None,
                check_in_method="manual" if self.check_in else None,
                created_at=c.at(0, 14, 5),
            )
        )
        for result, who, hh, mm in (
            ("scanned", None, 11, 2),
            ("scanned", u["VD"], 14, 3),
            ("registered", u["VD"], 14, 5),
            ("scanned", u["GB"], 15, 40),
        ):
            self.db.add(
                InviteRedemption(
                    invite_id=inv.id, user_id=who, result=result, created_at=c.at(0, hh, mm)
                )
            )
        for cat, label, amount in (
            ("court", "Tiền sân 2 sân × 2 giờ × 120.000", 480_000),
            ("shuttle", "Cầu Yonex AS40", 150_000),
            ("water", "Nước", 40_000),
        ):
            self.db.add(
                SessionExpense(session_id=tonight.id, category=cat, label=label, amount=amount)
            )
        await self.db.flush()

        # ---- money, in time order (bank: 3.790.000 − 520.000 + 150.000 − 120.000 + 150.000)
        fund = await self.ledger.lock(fund)
        await self.charges.create(
            fund, u["QA"], "monthly_dues", f"Quỹ tháng {prev.month}", 150_000, due_prev,
            period=prev_month,
        )  # fmt: skip
        await self.charges.create(
            fund, u["QA"], "session_fee", f"Buổi {c.day(-7):%d/%m}", 50_000, c.day(-7),
            session_id=past12.id,
        )  # fmt: skip
        for key in ("QA", "TK", "MQ", "TH"):
            await self.charges.create(
                fund, u[key], "monthly_dues", f"Quỹ tháng {c.today.month}", 150_000, due_this,
                period=this_month,
            )  # fmt: skip
        await self.expense(
            fund, 1040, f"Tiền sân {c.day(-2):%d/%m}", "court", 520_000, u["BP"],
            c.at(-2, 21, 40), approved_at=c.at(-2, 21, 50), paid_at=c.at(-2, 22, 0),
        )  # fmt: skip
        await self.topup(fund, u["MQ"], "M3QF7A", 150_000, c.at(-2, 10, 5))
        await self.expense(
            fund, 1041, f"Tiền nước {c.day(-1):%d/%m}", "water", 120_000, u["TK"],
            c.at(-1, 21, 45), approved_at=c.at(0, 8, 30), paid_at=c.at(0, 8, 40),
            session_id=yday.id,
        )  # fmt: skip
        await self.topup(fund, u["TH"], "K7P2QX", 150_000, c.at(0, 9, 12))
        await self.expense(
            fund, 1042, "Mua 2 hộp cầu Yonex AS40", "shuttle", 1_240_000, u["TK"],
            c.at(0, 7, 50),
        )  # fmt: skip
        await self.expense(
            fund, 1043, "Thuê sân giải nội bộ tháng 12", "court", 2_400_000, u["BP"],
            c.at(-1, 16, 0), required=2,
        )  # fmt: skip
        fund.expense_seq = 1043
        await self.db.flush()
        # tonight's costs are held (BR-05-20): available = 3.450.000 − 670.000 = 2.780.000
        await sync_session_hold(self.db, tonight, 670_000)

        # ---- yesterday's ranked match: A (TK + MQ) beat B (VĐ + HN) 2–1, +18 / −18
        await self.match(yday, season)
        self._q7 = club
        self._tonight, self._inv = tonight, inv
        self._mt_request = mt_req

    async def session(
        self,
        club: Club,
        title: str,
        venue: str,
        courts: tuple[str, ...],
        start: datetime,
        end: datetime,
        *,
        created_by: uuid.UUID,
        status: str,
        people: tuple[str, ...],
        checked_in: bool = False,
        capacity: int = 8,
        audience: str = "club_members",
        elo: tuple[int, int] | None = None,
        closes: datetime | None = None,
        subsidy: int = 0,
    ) -> Session:
        s = Session(
            club_id=club.id,
            created_by=created_by,
            title=title,
            venue_id=VENUE_IDS[venue],
            start_at=start,
            end_at=end,
            capacity=capacity,
            audience=audience,
            elo_min=elo[0] if elo else None,
            elo_max=elo[1] if elo else None,
            shuttle_type="Yonex AS40",
            fund_subsidy=subsidy,
            cost_split="equal_checked_in",
            registration_closes_at=closes,
            status=status,
            cancel_free_hours=4,
            ranked_default=True,
            event_types=["MD"],
            created_at=start - timedelta(days=5),
            settled_at=end + timedelta(hours=1) if status == "settled" else None,
            settled_by=self.u["LN"] if status == "settled" else None,
            expenses_confirmed_at=end if status == "settled" else None,
        )
        self.db.add(s)
        await self.db.flush()
        for name in courts:
            self.db.add(SessionCourt(session_id=s.id, court_id=await self.court(venue, name)))
        for slot, key in enumerate(people, start=1):
            self.db.add(
                SessionRegistration(
                    session_id=s.id,
                    user_id=self.u[key],
                    status="checked_in" if checked_in else "registered",
                    slot_no=slot,
                    source="manual",
                    checked_in_at=(min(start, utcnow()) if checked_in else None),
                    check_in_method="manual" if checked_in else None,
                    created_at=start - timedelta(days=2, minutes=-slot * 7),
                )
            )
        await self.db.flush()
        return s

    async def topup(
        self, fund: Fund, user_id: uuid.UUID, code: str, amount: int, at: datetime
    ) -> None:
        """A paid VietQR intent booked like the reconcile step does (T1): pays the open
        charges by due date, the rest becomes prepaid credit."""
        open_charges = await self.charges.open_charges(fund.id, user_id)
        allocations = {str(ch.id): ch.outstanding for ch in open_charges}
        pi = PaymentIntent(
            fund_id=fund.id,
            user_id=user_id,
            amount=amount,
            code=code,
            transfer_content=f"{fund.transfer_prefix} {code}",
            allocations=allocations,
            status="paid",
            expires_at=at + timedelta(minutes=15),
            paid_amount=amount,
            paid_at=at,
            created_at=at - timedelta(minutes=2),
        )
        self.db.add(pi)
        await self.db.flush()
        await self.charges.receive(
            fund,
            user_id,
            amount,
            allocations,
            ref_type="payment_intent",
            ref_id=pi.id,
            memo=f"Nạp quỹ · {pi.transfer_content}",
            occurred_at=at,
        )

    async def expense(
        self,
        fund: Fund,
        n: int,
        title: str,
        category: str,
        amount: int,
        requested_by: uuid.UUID,
        submitted_at: datetime,
        *,
        approved_at: datetime | None = None,
        paid_at: datetime | None = None,
        required: int = 1,
        session_id: uuid.UUID | None = None,
    ) -> ExpenseRequest:
        status = "paid" if paid_at else "approved" if approved_at else "pending"
        req = ExpenseRequest(
            fund_id=fund.id,
            code=f"EXP-{n}",
            title=title,
            category=category,
            amount=amount,
            payout_mode="reimburse",
            beneficiary={},
            requested_by=requested_by,
            required_approvals=required,
            status=status,
            submitted_at=submitted_at,
            decided_at=approved_at,
            session_id=session_id,
            created_at=submitted_at,
        )
        self.db.add(req)
        await self.db.flush()
        if approved_at:
            self.db.add(
                ExpenseApproval(
                    expense_request_id=req.id,
                    approver_id=self.u["LN"],
                    approver_role="treasurer",
                    step=1,
                    decision="approve",
                    created_at=approved_at,
                )
            )
        if paid_at:
            entry = await self.ledger.post(
                fund,
                "expense_payout",
                [
                    (await self.ledger.account(fund.id, "expense", None, category), amount),
                    (await self.ledger.bank(fund.id), -amount),
                ],
                ref_type="expense_request",
                ref_id=req.id,
                memo=f"#{req.code} · {title}",
                actor_id=self.u["LN"],
                occurred_at=paid_at,
            )
            req.paid_at, req.paid_by, req.paid_entry_id = paid_at, self.u["LN"], entry.id
        await self.db.flush()
        return req

    async def match(self, s: Session, season: Season) -> None:
        u = self.u
        started, ended = s.start_at + timedelta(minutes=15), s.start_at + timedelta(minutes=70)
        m = Match(
            session_id=s.id,
            club_id=s.club_id,
            event_type="MD",
            is_ranked=True,
            best_of=3,
            court_label="Sân 2",
            scorer_id=u["TK"],
            status="confirmed",
            winner_team="A",
            started_at=started,
            ended_at=ended,
            k_factor=32,
            expected_a=Decimal("0.4325"),
            end_reason="completed",
            confirm_deadline_at=ended + timedelta(hours=24),
            confirmed_at=ended + timedelta(minutes=5),
            created_by=u["TK"],
            created_at=started - timedelta(minutes=5),
        )
        self.db.add(m)
        await self.db.flush()
        # CANON ratings are the values *after* this match (TK 1.420 = 1.402 + 18).
        lineup = (("TK", "A", 1), ("MQ", "A", 2), ("VD", "B", 1), ("HN", "B", 2))
        for key, team, pos in lineup:
            after = next(p.rating for p in NAMED if p.key == key)
            delta = 18 if team == "A" else -18
            self.db.add(
                MatchParticipant(
                    match_id=m.id,
                    user_id=u[key],
                    team=team,
                    position=pos,
                    rating_before=after - delta,
                    rating_after=after,
                    delta=delta,
                )
            )
            self.db.add(
                RatingEvent(
                    user_id=u[key],
                    match_id=m.id,
                    season_id=season.id,
                    rating_before=after - delta,
                    rating_after=after,
                    delta=delta,
                    reason="match",
                    created_at=ended + timedelta(minutes=5),
                )
            )
        for no, (a, b) in enumerate(((21, 18), (19, 21), (21, 15)), start=1):
            self.db.add(
                MatchGame(
                    match_id=m.id,
                    game_no=no,
                    score_a=a,
                    score_b=b,
                    winner_team="A" if a > b else "B",
                )
            )
        for team, key in (("A", "TK"), ("B", "HN")):
            self.db.add(
                MatchConfirmation(
                    match_id=m.id, team=team, user_id=u[key], method="tap", decision="confirm"
                )
            )
        await self.db.flush()
        self._match_id = m.id

    # ------------------------------------------------------------------ other clubs
    async def other_clubs(self) -> None:
        c, u, f = self.c, self.u, self.filler
        pmh = await self.club(
            "Cầu Lông Sáng Phú Mỹ Hưng", "cau-long-sang-phu-my-hung", u["TK"], monogram="PMH",
            venue="ky_hoa", monthly_dues=100_000,
            created_at=datetime(2026, 10, 5, 8, 0, tzinfo=VN_TZ),
            description="Đánh sáng T2 · T4 · T6 06:00 tại Sân Kỳ Hòa",
        )  # fmt: skip
        if pmh is not None:
            await self.fill(pmh, 12, start=0)
            self.schedule(pmh, (1, 3, 5), time(6, 0), time(8, 0), "ky_hoa")
            self.invite("PMH6AM", "club", pmh.id, u["TK"], requires_approval=True)
            await self.link_bank(
                pmh, account_no="190366228899", bank="TCB", holder="CAU LONG SANG PMH",
                prefix="PMH", opening=640_000, opening_at=c.at(-40, 8, 0),
            )  # fmt: skip
            for i, uid in enumerate((f[30], f[31], f[32])):
                self.db.add(
                    ClubJoinRequest(
                        club_id=pmh.id, user_id=uid, status="pending",
                        expires_at=c.at(14 - i, 7, 0), created_at=c.at(-i, 7, 0),
                    )
                )  # fmt: skip

        itsg = await self.club(
            "Hội Cầu Lông IT SG", "hoi-cau-long-it-sg", u["DT"], monogram="ITS",
            venue="than_son", monthly_dues=100_000, area="hcm_tan_binh",
            description="Dân IT Sài Gòn đánh cầu sáng Thứ Bảy 08:00",
        )  # fmt: skip
        if itsg is not None:
            await self.add(itsg, u["TK"])
            await self.fill(itsg, 18, start=12)
            self.schedule(itsg, (6,), time(8, 0), time(10, 0), "than_son")
            await self.link_bank(
                itsg, account_no="0071000123456", bank="VCB", holder="HOI CAU LONG IT SG",
                prefix="ITSG", opening=1_200_000, opening_at=c.at(-60, 8, 0),
            )  # fmt: skip

        rm = await self.club(
            "CLB Rạch Miễu Weekend", "clb-rach-mieu-weekend", f[0], monogram="RMW",
            venue="rach_mieu", area="hcm_phu_nhuan",
        )  # fmt: skip
        if rm is not None:
            await self.fill(rm, 36, start=1)
            self.invite("RMWKND", "club", rm.id, f[0], requires_approval=True)
            self.db.add(
                ClubJoinRequest(
                    club_id=rm.id, user_id=u["TK"], status="pending",
                    message="Mình muốn đánh thêm cuối tuần.", expires_at=c.at(12, 20, 0),
                    created_at=c.at(-2, 20, 0),
                )
            )  # fmt: skip

        bt = await self.club(
            "Smash Đêm Bình Thạnh", "smash-dem-binh-thanh", u["KL"], monogram="SĐB",
            area="hcm_binh_thanh",
        )  # fmt: skip
        if bt is not None:
            await self.fill(bt, 15, start=20)
            inv = ClubInvitation(
                club_id=bt.id, invitee_id=u["TK"], invited_by=u["KL"], status="pending",
                message="Vào đánh đêm với tụi mình nha!", expires_at=c.at(6, 21, 0),
                created_at=c.at(-1, 21, 0),
            )  # fmt: skip
            self.db.add(inv)
            await self.db.flush()
            self._bt, self._bt_inv = bt, inv

        for name, slug, mono, mode, size, code, start in (
            ("Badminton Thủ Đức Club", "badminton-thu-duc-club", "BTĐ", "open", 42, "TDCLUB", 2),
            ("Cầu Lông Nữ Q3", "cau-long-nu-q3", "NQ3", "approval", 20, "NUQ3HK", 5),
            ("Kèo Trưa Văn Phòng Q1", "keo-trua-van-phong-q1", "VQ1", "open", 28, "VPTRUA", 9),
        ):
            club = await self.club(name, slug, f[start], monogram=mono, join_mode=mode)
            if club is None:
                continue
            await self.fill(club, size, start=start + 1)
            self.invite(code, "club", club.id, f[start], requires_approval=mode == "approval")
        await self.db.flush()

    # ------------------------------------------------------------------ notifications
    async def notify(
        self,
        key: str,
        user: str,
        type_: str,
        params: dict[str, Any],
        at: datetime,
        *,
        club: Club | None,
        actor: str | None = None,
        entity: dict[str, str] | None = None,
        read: bool = False,
    ) -> None:
        r = render(
            type_,
            params,
            club_id=str(club.id) if club else None,
            actor_id=str(self.u[actor]) if actor else None,
            entity=entity,
        )
        res = await self.db.execute(
            pg_insert(Notification)
            .values(
                id=new_id(),
                user_id=self.u[user],
                category=r.category,
                type=type_,
                title=r.title,
                body=r.body,
                data=r.data,
                club_id=club.id if club else None,
                actor_id=self.u[actor] if actor else None,
                priority=r.priority,
                collapse_key=r.collapse_key,
                dedupe_key=f"{DEDUPE_PREFIX}{user}:{key}",
                created_at=at,
                read_at=at + timedelta(hours=1) if read else None,
                pushed_at=at,  # history: already delivered, nothing for the dispatcher
                push_due_at=None,
            )
            .on_conflict_do_nothing(index_elements=["dedupe_key"])
            .returning(Notification.id)
        )
        if res.scalar() is not None:
            self.report.notifications_created += 1

    async def notifications(self) -> None:
        """CANON "Thông báo (hôm nay, 19/11)" for Tuấn Kiệt, plus the approver inboxes J5 needs.
        Only written when this run created Smashers Q7 (ids come from that subtree)."""
        q7 = getattr(self, "_q7", None)
        if q7 is None:
            return
        c, s, inv = self.c, self._tonight, self._inv
        when = s.start_at.astimezone(VN_TZ).strftime("%H:%M %d/%m")
        fund = await self.ledger.fund_of_club(q7.id)
        exp = {
            r.code: r
            for r in (
                await self.db.scalars(
                    select(ExpenseRequest).where(ExpenseRequest.fund_id == fund.id)
                )
            ).all()
        }

        def exp_params(code: str) -> dict[str, Any]:
            r = exp[code]
            return {"code": code, "amount": vnd(r.amount), "club_id": q7.id, "expense_id": r.id}

        def exp_entity(code: str) -> dict[str, str]:
            return {"type": "expense_request", "id": str(exp[code].id)}

        # today
        await self.notify(
            "last_slot", "TK", "session_last_slot",
            {"title": s.title, "when": when, "session_id": s.id}, c.at(0, 14, 6), club=q7,
        )  # fmt: skip
        await self.notify(
            "exp1041_approved", "TK", "expense_approved", exp_params("EXP-1041"), c.at(0, 8, 30),
            club=q7, actor="LN", entity=exp_entity("EXP-1041"),
        )  # fmt: skip
        mt = self._mt_request
        join = {"actor": "Lê Mai Trang", "club": q7.name, "club_id": q7.id, "request_id": mt.id}
        for who in ("TK", "MH"):
            await self.notify(
                "join_mt", who, "join_request", join, c.at(0, 11, 20), club=q7, actor="MT",
                entity={"type": "club_join_request", "id": str(mt.id)},
            )  # fmt: skip
        await self.notify(
            "invite_vd", "TK", "registration_via_invite",
            {"actor": "Văn Đức", "slot_no": 7, "title": s.title, "session_id": s.id,
             "invite_id": inv.id},
            c.at(0, 14, 5), club=q7, actor="VD",
        )  # fmt: skip
        # yesterday
        await self.notify(
            "elo_yday", "TK", "match_rating_updated",
            {"match_id": self._match_id, "delta": "+18", "after": "1.420", "tier": "Vàng II",
             "result": "Thắng 2–1 · "},
            c.at(-1, 20, 25), club=q7, entity={"type": "match", "id": str(self._match_id)},
            read=True,
        )  # fmt: skip
        # this week
        await self.notify(
            "dues_this_month", "TK", "dues_charged",
            {"period": f"{c.today.month:02d}/{c.today.year}", "amount": vnd(150_000),
             "due": f"25/{c.today.month:02d}", "club_id": q7.id},
            c.at(-3, 9, 0), club=q7, read=True,
        )  # fmt: skip
        bt = getattr(self, "_bt", None)
        if bt is not None:
            await self.notify(
                "invite_bt", "TK", "club_invitation",
                {"actor": "Khánh Linh", "club": bt.name, "invitation_id": self._bt_inv.id},
                c.at(-1, 21, 0), club=bt, actor="KL",
                entity={"type": "club_invitation", "id": str(self._bt_inv.id)},
            )  # fmt: skip
        # J5 approvers: Lan Ngọc (Thủ quỹ) and Minh Hoàng (Chủ nhiệm)
        await self.notify(
            "exp1042_request", "LN", "expense_approval_request",
            {**exp_params("EXP-1042"), "actor": "Tuấn Kiệt"}, c.at(0, 7, 50), club=q7,
            actor="TK", entity=exp_entity("EXP-1042"),
        )  # fmt: skip
        for who in ("LN", "MH"):
            await self.notify(
                "exp1043_request", who, "expense_approval_request",
                {**exp_params("EXP-1043"), "actor": "Bích Phương"}, c.at(-1, 16, 0), club=q7,
                actor="BP", entity=exp_entity("EXP-1043"),
            )  # fmt: skip

    async def feed(self) -> None:
        """CANON Bảng tin (F09 §6), only with the Smashers Q7 subtree of this run."""
        from app.scripts.seed_feed import seed_feed

        q7 = getattr(self, "_q7", None)
        if q7 is None:
            return
        await seed_feed(
            self.db, q7.id, self.u, self.c,
            match_id=getattr(self, "_match_id", None), tonight_id=self._tonight.id,
        )  # fmt: skip

    # ------------------------------------------------------------------ run
    async def run(self) -> SeedReport:
        _mute_outbox(self.db)
        await self.ensure_venues()
        season = await self.season()
        await self.users(season)
        await self.smashers_q7(season)
        await self.other_clubs()
        await self.notifications()
        await self.feed()
        await self.db.flush()
        await self.resolve_ids()
        return self.report

    async def resolve_ids(self) -> None:
        """Ids the demo needs, looked up by natural key so a re-run reports them too."""
        ids = self.report.ids
        ids["tuan_kiet_user_id"] = str(self.u["TK"])
        club = await self.db.scalar(select(Club).where(Club.slug == "clb-smashers-q7"))
        if club is None:
            return
        ids["smashers_q7_club_id"] = str(club.id)
        fund = await self.ledger.fund_of_club(club.id)
        ids["smashers_q7_fund_id"] = str(fund.id)
        for code, key in (("8QXK2M", "tonight_session_id"), ("R4TW7N", "saturday_session_id")):
            target = await self.db.scalar(select(Invite.target_id).where(Invite.code == code))
            if target is not None:
                ids[key] = str(target)
        match_id = await self.db.scalar(
            select(Match.id).where(Match.club_id == club.id, Match.status == "confirmed").limit(1)
        )
        if match_id is not None:
            ids["yesterday_match_id"] = str(match_id)


async def seed(
    db: AsyncSession,
    *,
    today: date,
    tonight: time = time(19, 30),
    check_in: bool = False,
    password: str = DEFAULT_PASSWORD,
    webhook_secret: str = DEFAULT_WEBHOOK_SECRET,
) -> SeedReport:
    """Writes the CANON demo data in ``db`` (the caller commits)."""
    return await Seeder(
        db,
        Clock(today, tonight),
        password=password,
        webhook_secret=webhook_secret,
        check_in=check_in,
    ).run()


async def _main(args: argparse.Namespace) -> None:
    from app.core.db import SessionLocal, engine

    today = date.fromisoformat(args.today) if args.today else utcnow().astimezone(VN_TZ).date()
    hh, mm = (int(x) for x in args.tonight.split(":"))
    async with SessionLocal() as db:
        report = await seed(
            db,
            today=today,
            tonight=time(hh, mm),
            check_in=args.check_in,
            password=os.environ.get("SEED_PASSWORD", DEFAULT_PASSWORD),
            webhook_secret=os.environ.get("SEED_WEBHOOK_SECRET", DEFAULT_WEBHOOK_SECRET),
        )
        await db.commit()
    await engine.dispose()
    out = report.as_dict()
    out["login"] = {
        "email": email_of("Tuấn Kiệt"),
        "password": "$SEED_PASSWORD" if os.environ.get("SEED_PASSWORD") else DEFAULT_PASSWORD,
        "other_users": f"<ten.khong.dau>@{EMAIL_DOMAIN}, e.g. {email_of('Lan Ngọc')}",
    }
    out["bank_webhook"] = {
        "url": f"/api/v1/webhooks/bank/{WEBHOOK_PROVIDER}",
        "account_no": Q7_ACCOUNT_NO,
        "secret": "$SEED_WEBHOOK_SECRET"
        if os.environ.get("SEED_WEBHOOK_SECRET")
        else DEFAULT_WEBHOOK_SECRET,
    }
    print(json.dumps(out, ensure_ascii=False, indent=2))  # noqa: T201


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--today", help="CANON 'hôm nay' (YYYY-MM-DD); default: today in VN")
    ap.add_argument("--tonight", default="19:30", help="start of tonight's session (HH:MM)")
    ap.add_argument(
        "--check-in",
        action="store_true",
        help="check the 7 registered players in (J1 pairing needs checked-in players; check-in "
        "normally opens 60 minutes before the start)",
    )
    asyncio.run(_main(ap.parse_args()))


if __name__ == "__main__":
    main()
