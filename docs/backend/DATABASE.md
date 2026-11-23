# Cơ sở dữ liệu: triển khai ERD

> Mô hình logic (bảng, cột, enum, bất biến) nằm ở [ERD 1.1](../spec/ERD.md). Tài liệu này mô tả **cách hiện thực**: bảng nào làm trước, thứ tự migration, trigger và hàm, bảng hạ tầng, seed, lưu giữ.

## 1. Bảng theo giai đoạn
**68 bảng nghiệp vụ** chia thành **48 bảng cho MVP (P0)** và **20 bảng cho P1**. Có thêm 2 bảng hạ tầng (§4).

| Domain | MVP (P0) | P1 |
|---|---|---|
| Danh tính & hồ sơ | `users`, `user_identities`, `auth_sessions`, `devices`, `otp_challenges`, `email_suppressions`, `user_consents`, `player_profiles`, `user_settings` (9) | `user_blocks`, `reports`, `data_export_requests` (3) |
| Elo | `seasons`, `tier_definitions`, `player_ratings`, `rating_events` (4) | `badges`, `user_badges`, `leaderboard_snapshots` (3) |
| CLB | `clubs`, `club_members`, `club_schedules`, `club_join_requests`, `club_invitations`, `club_finance_policies` (6) | `club_ownership_transfers` (1) |
| Phân quyền & audit | `club_member_roles`, `step_up_challenges`, `audit_logs` (3) | `member_permission_overrides`, `audit_checkpoints` (2) |
| Sân | `venues`, `courts` (2), dùng làm danh mục để chọn sân khi tạo buổi | `pricing_rules`, `bookings`, `club_court_holds`, `venue_reviews` (4) |
| Buổi | `sessions`, `session_series`, `session_courts`, `session_registrations`, `session_expenses` (5) | — |
| Trận | `matches`, `match_participants`, `match_games`, `score_events`, `match_confirmations` (5) | — |
| Quỹ | `funds`, `ledger_accounts`, `journal_entries`, `postings`, `charges`, `grace_periods`, `grace_period_charges`, `payment_intents`, `bank_transactions`, `expense_requests`, `expense_approvals`, `fund_holds` (12) | — |
| Mời | `invites`, `invite_redemptions` (2) | — |
| Thông báo | `notifications` (1) | — |
| Cộng đồng | — | `posts`, `post_media`, `post_tags`, `comments`, `reactions` (5) |
| Gói Pro | — | `subscriptions`, `billing_events` (2) |
| **Tổng** | **48** | **20** |

Lý do `audit_logs` và `step_up_challenges` được làm ngay từ MVP: F04 xếp vào P1, nhưng duyệt chi (UC-08-06, P0) bắt buộc phải xác thực lại và ghi audit.

## 2. Model SQLAlchemy
- Mỗi domain một file trong `app/models/` (ERD §13). Lớp cơ sở `Base` có:
  - `id: Mapped[UUID]`, sinh **UUIDv7 ở phía ứng dụng** (thư viện `uuid-utils`, có thể sắp xếp theo thời gian). DB dự phòng bằng `gen_random_uuid()`.
  - `created_at`, `updated_at` (`server_default=func.now()`; trigger `set_updated_at`).
- **Enum:** khai báo `Literal[...]` trong Python, kèm `CheckConstraint` sinh từ cùng một nguồn (`app/models/enums.py`) để không lệch giữa code và DB.
- **Tiền:** dùng `BigInteger`, không dùng `Numeric`, không dùng float. Pydantic dùng `int` kèm `ge=0` khi cần.
- **PostGIS:** `geoalchemy2.Geography("POINT", srid=4326)`.
- **Khoảng thời gian:** `TSTZRANGE` (`sqlalchemy.dialects.postgresql`).
- **Mảng:** `ARRAY(Text)`. **JSON:** `JSONB` kèm schema Pydantic để validate khi ghi.
- **Quan hệ:** mặc định `lazy="raise"` để bắt lỗi truy vấn N+1; khi cần thì chủ động dùng `selectinload`.

## 3. Thứ tự migration (Alembic)
```mermaid
flowchart LR
  m1[0001 extensions + hàm] --> m2[0002 hạ tầng] --> m3[0003 identity + profile] --> m4[0004 rating] --> m5[0005 venues lõi]
  m5 --> m6[0006 clubs] --> m7[0007 rbac + audit] --> m8[0008 fund] --> m9[0009 sessions] --> m10[0010 matches] --> m11[0011 invites] --> m12[0012 notifications]
  m12 --> p1[0101 venues đặt sân] & p2[0102 social] & p3[0103 billing] & p4[0104 rbac nâng cao] & p5[0105 profile phụ]
```

| Rev | Nội dung | Ghi chú |
|---|---|---|
| 0001 | `CREATE EXTENSION postgis, btree_gist, pg_trgm, citext, unaccent, pgcrypto`; hàm `set_updated_at()`, `f_unaccent(text) IMMUTABLE` | `pgcrypto` dùng cho `digest()` của chuỗi hash audit |
| 0002 | `outbox_events`, `idempotency_keys` | §4 |
| 0003 | `users`, `user_identities`, `auth_sessions`, `devices`, `otp_challenges`, `user_consents`, `player_profiles`, `user_settings`, `step_up_challenges` | `step_up_challenges` làm sớm cho xoá tài khoản / gỡ danh tính; FK `club_id` thêm ở 0006 |
| 0004 | `seasons`, `tier_definitions` (kèm dữ liệu thang hạng), `player_ratings`, `rating_events` | `rating_events.match_id` chưa đặt FK ở bước này, thêm ở 0010 |
| 0005 | `venues` (GIST), `courts` | Seed 4 venue CANON |
| 0006 | `clubs`, `club_members`, `club_schedules`, `club_finance_policies`, `club_join_requests`, `club_invitations` | I-02 |
| 0007 | `club_member_roles` (I-01, I-15), `audit_logs` (trigger chuỗi hash, `REVOKE UPDATE, DELETE`) | |
| 0008 | Toàn bộ 12 bảng quỹ; trigger `ledger_check_balance` (DEFERRABLE INITIALLY DEFERRED), `ledger_immutable`, `fund_balance_cache`, `fund_held_cache` | `fund_holds.session_id` và `expense_requests.session_id` chưa đặt FK ở bước này |
| 0009 | 5 bảng buổi; `ALTER TABLE fund_holds/expense_requests ADD FOREIGN KEY (session_id)` | I-04, I-16 |
| 0010 | 5 bảng trận; `ALTER TABLE rating_events ADD FK match_id` | I-09, I-14 |
| 0011 | `invites`, `invite_redemptions` | I-10 |
| 0012 | `notifications` | I-21; index `(user_id, read_at, created_at DESC)` |
| 0101 | `pricing_rules`, `bookings` (EXCLUDE, I-03), `club_court_holds`, `venue_reviews` (I-20); FK `session_courts.booking_id` | |
| 0102 | `posts`, `post_media`, `post_tags`, `comments`, `reactions` | |
| 0103 | `subscriptions` (I-19), `billing_events` | |
| 0104 | `member_permission_overrides`, `club_ownership_transfers`, `audit_checkpoints` | |
| 0105 | `user_blocks`, `reports`, `data_export_requests`, `badges` (kèm seed), `user_badges`, `leaderboard_snapshots` | |

**Thứ tự đã hiện thực (22/11/2026):** 0001 extensions → 0002 hạ tầng → 0003 identity + profile (+ `step_up_challenges`) → 0004 rating → 0005 venues lõi → 0006 clubs → 0007 rbac + audit → **0008 sessions → 0009 invites → 0010 `sessions.changed_at` → 0011 quỹ** (12 bảng, trigger sổ kép, FK `fund_holds.session_id` / `expense_requests.session_id` đặt luôn vì bảng buổi đã có) → 0012 dọn auth → **0013 trận đấu** (5 bảng §7, FK `rating_events.match_id`, I-09, I-14, trigger `score_events_append_only`, `uq_rating_events_match_user`; ERD §14 v1.8) → **0014 đăng nhập email + OTP** (`otp_challenges.email` / `status` / `delivery_status`, `user_identities.provider = 'email'`, bảng `email_suppressions`; ERD §14 v1.9) → **0015 mật khẩu** (`users.password_hash` argon2id, `users.password_changed_at`, `otp_challenges.purpose = 'reset_password'`; ERD §14 v1.10). Thông báo dùng số kế tiếp.

**Quy tắc viết migration:**
- Viết tay và **review** file autogenerate, vì autogenerate không sinh được trigger, EXCLUDE hay partial index.
- Mỗi migration phải có `downgrade()`, trừ những bước phá dữ liệu (ghi chú rõ trong file).
- Thay đổi trên bảng lớn đi theo trình tự **expand → backfill → contract**; tạo index bằng `CREATE INDEX CONCURRENTLY` (đặt trong khối `autocommit_block`).
- Sau mỗi migration, cập nhật [ERD §14](../spec/ERD.md#14-lịch-sử-thay-đổi) nếu schema logic thay đổi.

## 4. Bảng hạ tầng (không thuộc ERD nghiệp vụ)
```sql
CREATE TABLE outbox_events (
  id            uuid PRIMARY KEY,
  aggregate     text NOT NULL,          -- 'session', 'fund', 'match', …
  aggregate_id  uuid NOT NULL,
  event_type    text NOT NULL,          -- 'SessionRegistered', …
  payload       jsonb NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  published_at  timestamptz,
  attempts      int NOT NULL DEFAULT 0,
  last_error    text
);
CREATE INDEX outbox_unpublished ON outbox_events (created_at) WHERE published_at IS NULL;

CREATE TABLE idempotency_keys (
  user_id       uuid NOT NULL,
  key           text NOT NULL,          -- header Idempotency-Key (UUID của client)
  method        text NOT NULL,
  path          text NOT NULL,
  request_hash  bytea NOT NULL,         -- cùng key nhưng body khác → 422 IDEMPOTENCY_MISMATCH
  status_code   int,
  response      jsonb,
  created_at    timestamptz NOT NULL DEFAULT now(),
  expires_at    timestamptz NOT NULL DEFAULT now() + interval '24 hours',
  PRIMARY KEY (user_id, key)
);
```

## 5. Trigger và hàm trong DB
| Tên | Gắn vào | Việc làm | Liên quan |
|---|---|---|---|
| `set_updated_at()` | mọi bảng có `updated_at` | `NEW.updated_at = now()` | — |
| `f_unaccent(text)` | index trigram | Wrapper IMMUTABLE quanh `unaccent('unaccent', $1)` | Tìm kiếm (F11) |
| `ledger_check_balance()` | `postings` (CONSTRAINT TRIGGER, DEFERRABLE INITIALLY DEFERRED) | Khi commit: `SUM(amount)=0` và có ít nhất 2 dòng cho mỗi `entry_id` | I-05 |
| `ledger_immutable()` | `journal_entries`, `postings` (BEFORE UPDATE OR DELETE) | `RAISE EXCEPTION`, vì chỉ được sửa bằng bút toán đảo | NFR-07 |
| `fund_balance_cache()` | `postings` (AFTER INSERT) | Nếu tài khoản có `type='bank'` thì cộng vào `funds.balance_cache` | ERD §12 |
| `fund_held_cache()` | `fund_holds` (AFTER INSERT/UPDATE) | Tính lại `funds.held_cache` | ERD §12 |
| `audit_chain()` | `audit_logs` (BEFORE INSERT) | `pg_advisory_xact_lock(hashtext(club_id))`; `seq = max+1`; `prev_hash` lấy từ bản ghi trước; `hash = digest(prev_hash ‖ canonical_json, 'sha256')` | I-12 |
| `count_cache_*()` | `reactions`, `comments` | Cập nhật `posts.reaction_count` và `comment_count` | F09 (P1) |
| `venue_rating_cache()` | `venue_reviews` | Cập nhật `venues.rating_avg` và `review_count` | F07 (P1) |

Những thứ **không** làm bằng trigger mà để ở service: tính Elo, tất toán, đôn hàng chờ, sinh khoản phải thu. Đây là logic nghiệp vụ, cần test dễ và phát được sự kiện.

**Role trong DB:**
- `app_rw` (ứng dụng): bị thu hồi `UPDATE, DELETE` trên `audit_logs`, `journal_entries` và `postings`.
- `migrator`: dùng để chạy migration.
- `readonly`: dùng cho phân tích dữ liệu, chỉ có `SELECT`, không đọc được các cột `*_enc`.

## 6. Seed dữ liệu
| Script | Nội dung |
|---|---|
| Migration 0004 / 0105 | `tier_definitions` (Đồng → Kim Cương, các bậc III–I theo CANON; `max_rating` của Kim Cương là NULL), `badges` |
| `app/scripts/seed_canon.py` | Dữ liệu demo đúng theo [CANON.md](../design/CANON.md): mùa 2026; 4 venue và các court; 15 người dùng cùng hồ sơ và Elo; CLB Smashers Q7 (24 thành viên, vai trò, policy, quỹ có bút toán đầu kỳ bằng `equity` để số dư = **3.450.000**, tạm giữ **670.000**, #EXP-1042 và #EXP-1043, Lê Quốc Anh nợ **350.000**); CLB Phú Mỹ Hưng, Hội IT SG; buổi tối nay (7/8 slot, mã `8QXK2M`); trận 18/11 đã tính Elo (+18); thông báo hôm nay |
| `tests/factories.py` | factory_boy cho test, không dùng chung dữ liệu CANON |

Chạy script seed nhiều lần không bị nhân đôi dữ liệu (upsert theo khoá tự nhiên: SĐT, slug, mã).

## 7. Index chính
Danh sách đầy đủ xem ERD §11. Các index bổ sung khi hiện thực:
- `sessions (club_id, start_at)`; `sessions (start_at) WHERE audience <> 'club_members' AND status IN ('open','full')` cho kèo mở.
- `session_registrations (session_id, status)`; `(user_id, status, session_id)`.
- `charges (fund_id, user_id) WHERE status IN ('open','partially_paid')`.
- `payment_intents (transfer_content)` (unique); `(status, expires_at) WHERE status='pending'`.
- `score_events (match_id, seq)`.
- Các index trigram GIN: `clubs USING gin (f_unaccent(lower(name)) gin_trgm_ops)`, tương tự cho `player_profiles.display_name` và `venues.name`.
- `notifications (user_id, created_at DESC) WHERE read_at IS NULL`.
- `outbox_events` (§4), `audit_logs (club_id, seq)` (unique).

## 8. Lưu giữ, partition, ước lượng
| Bảng | Lưu giữ | Partition | Ước lượng sau 1 năm (1.000 CLB × 25 thành viên) |
|---|---|---|---|
| `score_events` | Giữ lâu dài, chỉ đọc lại khi xem diễn biến | Theo tháng (`occurred_at`) khi vượt 50 triệu dòng | Khoảng 200 nghìn trận × 120 sự kiện = 24 triệu |
| `notifications` | 90 ngày (job `notification_purge`) | Theo tháng (tuỳ chọn) | 25 nghìn người × 3/ngày × 90 ngày ≈ 7 triệu |
| `audit_logs` | **Vĩnh viễn**, không xoá | Theo năm nếu lớn | Nhỏ |
| `journal_entries`, `postings`, `bank_transactions` | **Tối thiểu 10 năm** (nghĩa vụ chứng từ tài chính của CLB) | — | Khoảng 2 triệu bút toán |
| `outbox_events` | Xoá sau 7 ngày kể từ khi đã publish | — | — |
| `idempotency_keys` | 24 giờ | — | — |
| `otp_challenges` | 24 giờ | — | — |
| `auth_sessions` đã thu hồi hoặc hết hạn | 30 ngày | — | — |
| PII của tài khoản đã xoá | Ẩn danh sau 72 giờ (F02) | — | — |

Backup: PITR 7 ngày cùng snapshot hằng ngày giữ 30 ngày; kiểm tra khôi phục mỗi quý (ARCHITECTURE §12).
