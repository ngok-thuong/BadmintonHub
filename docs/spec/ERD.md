# ERD: Mô hình dữ liệu BadmintonHub

> CSDL **PostgreSQL 16**, cài kèm các extension `postgis`, `btree_gist`, `pg_trgm`, `citext`, `unaccent` (hàm IMMUTABLE `f_unaccent()` để dựng index). ORM là SQLAlchemy 2, migration dùng Alembic (`badmintonhub-be`).
> Đây là nguồn sự thật cho tên bảng, cột và enum. Mọi tài liệu `features/` dùng đúng các tên ở đây.
> **Phiên bản 1.1** (20/11/2026): đã gộp các đề xuất từ 12 tài liệu chức năng, xem [§14 Lịch sử thay đổi](#14-lịch-sử-thay-đổi).

## 0. Quy ước
- **Khoá chính:** `id uuid`, sinh theo UUIDv7 để sắp xếp được theo thời gian. **Khoá ngoại** đặt tên `<entity>_id`.
- **Tên bảng:** snake_case, số nhiều. Cột thời gian là `timestamptz`. Mọi bảng có `created_at` và `updated_at` (default `now()`, cập nhật bằng trigger).
- **Tiền:** `bigint`, đơn vị VND, không có số thập phân. Không dùng `float`.
- **Xoá mềm:** cột `deleted_at` chỉ có ở `users`, `clubs`, `posts`, `comments`. Các bảng còn lại xoá cứng hoặc dùng cột trạng thái.
- **Enum:** dùng `text` kèm `CHECK (... IN (...))`, để đổi giá trị dễ hơn so với enum của PG. Danh sách enum ở §10.
- **Sổ quỹ:** ghi theo kiểu **sổ kép**. Các bảng `journal_entries` và `postings` **chỉ được ghi thêm** (append-only), sửa sai bằng bút toán đảo.
- **Bảng `audit_logs`:** chỉ ghi thêm, có chuỗi hash (`prev_hash` → `hash`). Quyền UPDATE và DELETE bị thu hồi ở cấp role DB.

## 1. Bức tranh tổng thể
```mermaid
flowchart TB
  subgraph Identity[Danh tính]
    users --- user_identities & auth_sessions & devices
    users --- player_profiles & user_settings
  end
  subgraph Rating[Elo]
    seasons --- player_ratings --- rating_events
  end
  subgraph Club[CLB]
    clubs --- club_members --- club_member_roles
    clubs --- club_schedules & club_join_requests & club_invitations
  end
  subgraph Venue[Sân]
    venues --- courts --- bookings
    venues --- pricing_rules & venue_reviews
    clubs --- club_court_holds
  end
  subgraph Session[Buổi]
    sessions --- session_registrations & session_expenses & session_courts
  end
  subgraph Match[Trận]
    matches --- match_participants & match_games & score_events & match_confirmations
  end
  subgraph Fund[Quỹ]
    funds --- ledger_accounts --- postings --- journal_entries
    funds --- charges & payment_intents & bank_transactions & expense_requests & fund_holds
  end
  subgraph Social[Cộng đồng]
    posts --- post_media & comments & reactions
  end
  subgraph Ops[Vận hành]
    invites --- invite_redemptions
    notifications
    subscriptions --- billing_events
    audit_logs & step_up_challenges
  end
  users --> club_members
  clubs --> sessions --> matches --> rating_events
  sessions --> charges
  clubs --> funds
  clubs --> posts
  clubs --> subscriptions
```

---

## 2. Danh tính & hồ sơ
```mermaid
erDiagram
  users ||--o{ user_identities : "đăng nhập bằng"
  users ||--o{ auth_sessions : "phiên"
  users ||--o{ devices : "thiết bị/push"
  users ||--|| player_profiles : "hồ sơ"
  users ||--|| user_settings : "cài đặt"
  users ||--o{ user_blocks : "chặn"
  users ||--o{ reports : "báo cáo"
  users ||--o{ otp_challenges : "OTP"
  users {
    uuid id PK
    text phone_e164 UK "nullable, +84…"
    citext email UK "nullable"
    text full_name "nullable"
    text avatar_url "nullable"
    text status "active|suspended|deleted"
    text password_hash "nullable, argon2id"
    timestamptz password_changed_at "nullable"
    timestamptz last_seen_at
    timestamptz deleted_at
    timestamptz email_verified_at
    timestamptz deletion_requested_at "đếm 72 giờ"
    timestamptz anonymized_at
  }
  user_identities {
    uuid id PK
    uuid user_id FK
    text provider "phone|email|google|facebook"
    text provider_uid UK "kèm provider; email = địa chỉ đã chuẩn hoá"
    timestamptz linked_at
    citext provider_email
    bool email_verified
  }
  auth_sessions {
    uuid id PK
    uuid user_id FK
    uuid device_id FK
    text refresh_token_hash
    timestamptz expires_at
    timestamptz revoked_at
    text prev_refresh_token_hash "phát hiện dùng lại"
    timestamptz rotated_at
    timestamptz last_active_at
    inet ip
    text user_agent
  }
  devices {
    uuid id PK
    uuid user_id FK
    text platform "ios|android"
    text push_token
    text app_version
    timestamptz last_active_at
    uuid installation_id UK
    text timezone
    text locale
    text public_key "Secure Enclave/Keystore cho step-up"
    timestamptz trusted_at
  }
  otp_challenges {
    uuid id PK
    text phone_e164 "nullable; đúng 1 trong phone_e164 / email"
    citext email "nullable (UC-01-08)"
    text code_hash
    text channel "sms|zalo|email"
    text status "pending|verified|failed|cancelled"
    int attempts
    timestamptz expires_at
    timestamptz consumed_at
    uuid user_id FK "nullable"
    text purpose "login|link_phone|link_email|link_account|step_up|reset_password"
    int send_count
    timestamptz last_sent_at
    inet ip
    text delivery_status "queued|sent|delivery_failed"
    text provider "resend|brevo|console"
    text provider_message_id
  }
  email_suppressions {
    citext email PK
    text reason "hard_bounce|complaint|manual"
    text provider
    timestamptz until "chặn gửi tới lúc này (30 ngày)"
  }
  player_profiles {
    uuid user_id PK,FK
    text full_name
    text display_name
    text avatar_key
    text bio
    date birth_date
    text gender "male|female|other"
    text handedness "right|left"
    text racket
    text[] events "MS|WS|MD|WD|XD"
    text[] areas "mã quận/huyện"
    text[] time_slots "early|noon|evening|weekend"
    int self_assessed_rating "1000|1200|1350|1500"
    timestamptz onboarded_at
  }
  user_settings {
    uuid user_id PK,FK
    jsonb notify "per category on/off, remind_before_min, quiet_hours{start,end}"
    text elo_visibility "public|club_members|private"
    bool searchable
    text invite_policy "anyone|club_members|nobody"
    text language "vi"
    text theme "light|system"
    bool phone_visible_to_club
  }
  user_blocks {
    uuid blocker_id PK,FK
    uuid blocked_id PK,FK
  }
  reports {
    uuid id PK
    uuid reporter_id FK "NULL = bộ lọc tự động"
    uuid club_id FK "hàng chờ CLB"
    text target_type "user|post|comment|club|fund_entry"
    uuid target_id
    text reason "spam|harassment|sensitive|violence|misinformation|other|auto"
    text status "open|reviewed|actioned|dismissed"
    text note
    uuid match_id FK
    uuid handled_by FK
    timestamptz handled_at
    text resolution "dismiss|hide"
    numeric moderation_score
  }
  users ||--o{ user_consents : "đồng ý"
  users ||--o{ data_export_requests : "xuất dữ liệu"
  user_consents {
    uuid id PK
    uuid user_id FK
    text document "terms|privacy|location|marketing"
    text version
    timestamptz granted_at
    timestamptz withdrawn_at
  }
  data_export_requests {
    uuid id PK
    uuid user_id FK
    text status "pending|ready|expired"
    text file_key
    timestamptz expires_at
  }
```

## 3. Elo, mùa giải & huy hiệu
```mermaid
erDiagram
  seasons ||--o{ player_ratings : ""
  users ||--o{ player_ratings : ""
  users ||--o{ rating_events : ""
  matches ||--o{ rating_events : "sinh ra"
  tier_definitions ||..o{ player_ratings : "suy ra hạng"
  badges ||--o{ user_badges : ""
  users ||--o{ user_badges : ""
  seasons {
    uuid id PK
    text name "Mùa 2026"
    date starts_on
    date ends_on
    bool is_current
  }
  player_ratings {
    uuid id PK
    uuid user_id FK
    uuid season_id FK
    int rating "mặc định từ self_assessed"
    int peak_rating
    int games_played
    int wins
    int provisional_left "5 → 0"
  }
  rating_events {
    uuid id PK
    uuid user_id FK
    uuid match_id FK "nullable nếu chỉnh tay"
    uuid season_id FK
    int rating_before
    int rating_after
    int delta
    text reason "match|match_void|manual_adjust|season_reset"
    uuid adjusted_by FK "nullable"
    text note "biên bản khi chỉnh tay"
  }
  tier_definitions {
    text code PK "gold_2"
    text name "Vàng II"
    int min_rating
    int max_rating "NULL = không trần (Kim Cương)"
    int sort_order
  }
  badges {
    text code PK "streak_4"
    text name
    text description
  }
  user_badges {
    uuid user_id PK,FK
    text badge_code PK,FK
    text period PK "'' hoặc 2026-11 cho huy hiệu theo tháng"
    timestamptz earned_at
  }
  users ||--o{ leaderboard_snapshots : ""
  leaderboard_snapshots {
    uuid id PK
    uuid club_id FK
    text period "month|season|all"
    text period_key "2026-11"
    uuid user_id FK
    int rank
    int rating
    timestamptz taken_at
  }
```

## 4. CLB, thành viên & phân quyền
```mermaid
erDiagram
  clubs ||--o{ club_members : ""
  users ||--o{ club_members : ""
  club_members ||--o{ club_member_roles : "vai trò + phạm vi"
  club_members ||--o{ member_permission_overrides : ""
  clubs ||--o{ club_schedules : "lịch cố định"
  clubs ||--o{ club_join_requests : ""
  clubs ||--o{ club_invitations : "mời trực tiếp"
  clubs ||--|| club_finance_policies : ""
  venues ||--o{ clubs : "sân nhà"
  clubs {
    uuid id PK
    text name
    citext slug UK
    text monogram "SQ7"
    text color
    text description
    text area_code
    uuid home_venue_id FK
    text join_mode "open|approval|invite_only"
    jsonb join_questions "<= 2 câu hỏi"
    bool listed "hiện trong tìm kiếm"
    int monthly_dues "150000"
    int elo_min
    int elo_max
    text plan "free|pro (cache từ subscriptions)"
    uuid created_by FK
    timestamptz deleted_at
  }
  club_members {
    uuid id PK
    uuid club_id FK
    uuid user_id FK
    text status "active|left|removed|banned"
    bool is_primary "CLB chính của user"
    text standing "good|restricted"
    timestamptz joined_at
    timestamptz left_at
  }
  club_member_roles {
    uuid id PK
    uuid club_id FK "denormalized cho I-01"
    uuid club_member_id FK
    text role "chairman|treasurer|pro_committee|member"
    jsonb scope "approval_limit, is_backup, max_bracket_pairs, can_adjust_elo, can_draw"
    uuid granted_by FK
    timestamptz granted_at
    timestamptz revoked_at
    uuid revoked_by FK
  }
  member_permission_overrides {
    uuid id PK
    uuid club_member_id FK
    text permission "members.approve, fund.expense.create, …"
    bool allowed
    uuid granted_by FK
    text reason "bắt buộc"
    timestamptz expires_at
    timestamptz revoked_at
  }
  club_schedules {
    uuid id PK
    uuid club_id FK
    int weekday "1=T2 … 7=CN"
    time start_time
    time end_time
    uuid venue_id FK
  }
  club_join_requests {
    uuid id PK
    uuid club_id FK
    uuid user_id FK
    uuid invite_id FK "nullable"
    text message
    jsonb answers
    text status "pending|approved|rejected|withdrawn|expired"
    uuid decided_by FK
    timestamptz decided_at
    timestamptz expires_at "+14 ngày"
  }
  club_invitations {
    uuid id PK
    uuid club_id FK
    uuid invitee_id FK
    uuid invited_by FK
    text status "pending|accepted|declined|expired"
    text message
    timestamptz expires_at
  }
  club_finance_policies {
    uuid club_id PK,FK
    bigint dual_approval_threshold "2000000"
    bool creator_cannot_approve "true"
    int dues_day_of_month "1"
    int restrict_after_months_overdue "2"
    bigint restrict_debt_over "300000"
    int grace_days "7"
    int cancel_free_hours "4"
    int dues_due_day "25"
    bigint require_receipt_above
    int expense_pending_ttl_days "14"
    bool feed_blocked_when_restricted "true"
  }
  clubs ||--o{ club_ownership_transfers : "chuyển giao Chủ nhiệm"
  club_ownership_transfers {
    uuid id PK
    uuid club_id FK
    uuid from_user_id FK
    uuid to_user_id FK
    text status "requested|accepted|declined|cancelled|expired"
    timestamptz expires_at "+72 giờ"
    uuid step_up_id FK
  }
```

## 5. Sân & đặt sân
```mermaid
erDiagram
  venues ||--o{ courts : ""
  venues ||--o{ pricing_rules : ""
  venues ||--o{ venue_reviews : ""
  courts ||--o{ bookings : ""
  clubs ||--o{ club_court_holds : ""
  courts ||--o{ club_court_holds : ""
  sessions ||--o{ bookings : "dùng cho"
  venues {
    uuid id PK
    text name
    text address
    text district_code
    geography location "Point 4326"
    jsonb open_hours
    text[] amenities
    text phone
    numeric rating_avg "cache"
    int review_count "cache"
    bool is_partner "đặt sân qua app"
    text status "active|closed"
    jsonb rating_base "sao nhập sẵn"
  }
  courts {
    uuid id PK
    uuid venue_id FK
    text name "Sân 3"
    text surface "pvc|wood"
    bool active
  }
  pricing_rules {
    uuid id PK
    uuid venue_id FK
    int weekday_mask "bit 1..7"
    time start_time
    time end_time
    bigint price_per_hour
    bool is_peak
    date valid_from
    date valid_to
  }
  bookings {
    uuid id PK
    uuid group_id "một lần giữ"
    uuid court_id FK
    uuid venue_id FK
    timestamptz start_at
    timestamptz end_at
    tstzrange period "EXCLUDE overlap, generated"
    uuid booked_by FK
    uuid club_id FK "nullable"
    uuid session_id FK "nullable"
    text status "held|confirmed|cancelled|expired"
    bigint price_total
    timestamptz hold_expires_at
    uuid club_court_hold_id FK "nullable"
    bigint price_base
    int discount_pct "10 nếu từ club_court_holds"
    bigint discount_amount
    timestamptz confirmed_at
    timestamptz cancelled_at
    uuid cancelled_by FK
  }
  club_court_holds {
    uuid id PK
    uuid club_id FK
    uuid court_id FK
    int weekday
    time start_time
    time end_time
    int discount_pct "10"
    date valid_from
    date valid_to
    text status "active|ended"
    uuid venue_id FK
    uuid created_by FK
    date generated_until
  }
  venue_reviews {
    uuid id PK
    uuid venue_id FK
    uuid user_id FK
    int stars "1..5"
    text body
    text[] tags
  }
  venue_bookmarks {
    uuid user_id PK
    uuid venue_id PK
    timestamptz created_at
  }
```

## 6. Buổi giao lưu
```mermaid
erDiagram
  clubs ||--o{ sessions : ""
  session_series ||--o{ sessions : "lặp lại"
  sessions ||--o{ session_courts : ""
  sessions ||--o{ session_registrations : ""
  sessions ||--o{ session_expenses : ""
  sessions ||--o| fund_holds : "tạm giữ"
  sessions ||--o{ matches : ""
  users ||--o{ session_registrations : ""
  sessions {
    uuid id PK
    uuid club_id FK "nullable = kèo tự do"
    uuid series_id FK "nullable"
    uuid created_by FK
    text title
    uuid venue_id FK
    timestamptz start_at
    timestamptz end_at
    int capacity "8"
    text audience "club_members|members_and_guests|public"
    int elo_min
    int elo_max
    bool allow_waitlist
    int waitlist_max "4"
    bool guests_need_approval
    text shuttle_type
    bigint fund_subsidy "150000"
    text cost_split "equal_checked_in|equal_registered|fixed"
    bigint fixed_fee "nullable"
    timestamptz registration_closes_at
    text status "draft|open|full|closed|ongoing|finished|settled|cancelled"
    text cancel_reason
    int cancel_free_hours "NULL thì lấy theo policy"
    bool ranked_default
    text[] event_types
    text notes
    timestamptz expenses_confirmed_at
    uuid settled_by FK
    timestamptz settled_at
  }
  session_series {
    uuid id PK
    uuid club_id FK
    text rrule "FREQ=WEEKLY;BYDAY=TH"
    jsonb template "các trường mặc định của session"
    date until
    date[] exdates "buổi bị bỏ trong chuỗi"
  }
  session_courts {
    uuid session_id PK,FK
    uuid court_id PK,FK
    uuid booking_id FK "nullable"
  }
  session_registrations {
    uuid id PK
    uuid session_id FK
    uuid user_id FK "nullable nếu khách không tài khoản"
    text guest_name
    text status "registered|waitlisted|cancelled|checked_in|no_show|pending_approval"
    int slot_no
    int waitlist_pos
    text source "manual|invite|search|admin"
    uuid invite_id FK
    bool is_guest
    timestamptz checked_in_at
    text check_in_method "qr|geo|manual"
    timestamptz cancelled_at
    bool cancel_fee_waived
    uuid cancelled_by FK
    text cancel_reason
    uuid decided_by FK
    timestamptz promoted_at "từ hàng chờ"
    timestamptz reminded_start_at "start_at đã nhắc session_reminder, NULL = chưa"
  }
  session_expenses {
    uuid id PK
    uuid session_id FK
    text category "court|shuttle|water|other"
    text label
    bigint amount
  }
```

## 7. Trận đấu & ghi điểm
```mermaid
erDiagram
  matches ||--|{ match_participants : "2 hoặc 4 người"
  matches ||--o{ match_games : "1..3 game"
  matches ||--o{ score_events : "nhật ký điểm"
  matches ||--o{ match_confirmations : ""
  users ||--o{ match_participants : ""
  matches {
    uuid id PK
    uuid session_id FK "nullable"
    uuid club_id FK
    text event_type "MS|WS|MD|WD|XD"
    bool is_ranked
    int best_of "3"
    int points_to_win "21"
    int point_cap "30"
    text court_label
    uuid scorer_id FK
    text status "scheduled|live|paused|finished|confirmed|disputed|void"
    text winner_team "A|B"
    timestamptz started_at
    timestamptz ended_at
    int k_factor "32"
    numeric expected_a "xác suất thắng của A"
    uuid scorer_device_id FK "khoá ghi điểm"
    text end_reason "completed|retired|walkover|cancelled"
    timestamptz confirm_deadline_at
  }
  match_participants {
    uuid match_id PK,FK
    uuid user_id PK,FK
    text team "A|B"
    int position "1|2"
    int rating_before
    int rating_after
    int delta
  }
  match_games {
    uuid match_id PK,FK
    int game_no PK
    int score_a
    int score_b
    text winner_team
  }
  score_events {
    uuid id PK
    uuid match_id FK
    bigint seq "tăng dần, idempotent"
    int game_no
    text kind "point|undo|serve_change|switch_ends|pause|resume|game_end|match_end"
    text team "A|B nullable"
    int score_a_after
    int score_b_after
    text server_team
    text server_side "left|right"
    uuid client_event_id UK "để đồng bộ offline"
    timestamptz occurred_at
    uuid recorded_by FK
    bigint reverts_seq "cho undo"
    timestamptz received_at "giờ server"
    uuid device_id FK
  }
  match_confirmations {
    uuid match_id PK,FK
    text team PK "A|B"
    uuid user_id FK
    text method "tap|qr"
    text decision "confirm|dispute"
    text note
  }
```

## 8. Quỹ CLB (sổ kép)
```mermaid
erDiagram
  clubs ||--|| funds : ""
  funds ||--o{ ledger_accounts : ""
  funds ||--o{ journal_entries : ""
  journal_entries ||--|{ postings : ">= 2 dòng, tổng = 0"
  ledger_accounts ||--o{ postings : ""
  funds ||--o{ charges : "khoản phải thu"
  users ||--o{ charges : ""
  grace_periods ||--|{ grace_period_charges : "phủ nhiều khoản"
  charges ||--o{ grace_period_charges : ""
  funds ||--o{ payment_intents : "nạp VietQR"
  payment_intents ||--o| bank_transactions : "khớp"
  funds ||--o{ bank_transactions : ""
  funds ||--o{ expense_requests : ""
  expense_requests ||--o{ expense_approvals : ""
  funds ||--o{ fund_holds : ""
  funds {
    uuid id PK
    uuid club_id FK,UK
    text bank_code "ICB (VietinBank)"
    text account_no_enc "mã hoá"
    text account_masked "•••• 8012"
    text account_holder "CLB SMASHERS Q7"
    text transfer_prefix "SMQ7"
    bigint balance_cache
    bigint held_cache
    text webhook_provider
    text webhook_secret_enc
    text webhook_secret_prev_enc "secret cũ khi xoay (BR-08-14)"
    timestamptz webhook_secret_prev_expires_at "hết nhận secret cũ (+24 giờ)"
    timestamptz last_reconciled_at
  }
  ledger_accounts {
    uuid id PK
    uuid fund_id FK
    text type "bank|member_receivable|member_credit|expense|income_dues|income_session|income_other|subsidy|equity"
    uuid user_id FK "cho receivable/credit"
    text category "court|shuttle|water|… (expense)"
  }
  journal_entries {
    uuid id PK
    uuid fund_id FK
    text kind "opening_balance|topup|dues_charge|session_charge|expense_payout|refund|waiver|credit_apply|guarantee_transfer|write_off|reversal|adjust"
    text ref_type
    uuid ref_id
    uuid reverses_id FK "nullable"
    text memo
    uuid created_by FK
    timestamptz occurred_at
  }
  postings {
    uuid id PK
    uuid entry_id FK
    uuid account_id FK
    bigint amount "dương = Nợ, âm = Có"
  }
  charges {
    uuid id PK
    uuid fund_id FK
    uuid user_id FK
    text kind "monthly_dues|session_fee|session_penalty|other"
    text period "2026-11"
    uuid session_id FK
    bigint amount
    bigint paid_amount
    date due_date
    text status "open|partially_paid|paid|waived|written_off"
    bigint waived_amount "0"
  }
  grace_periods {
    uuid id PK
    uuid fund_id FK
    uuid user_id FK
    bigint covered_amount "350000"
    uuid guarantor_id FK "Chủ nhiệm"
    timestamptz starts_at
    timestamptz ends_at "+7 ngày 23:59"
    text status "active|settled|expired_guarantor_charged|cancelled"
  }
  payment_intents {
    uuid id PK
    uuid fund_id FK
    uuid user_id FK
    bigint amount
    text transfer_content UK "SMQ7 K7P2QX"
    jsonb allocations "charge_id → amount"
    text status "pending|paid|expired|cancelled|mismatch"
    timestamptz expires_at "+15 phút"
    uuid bank_transaction_id FK
    bigint paid_amount
    bool paid_late
    uuid proof_media_id
  }
  bank_transactions {
    uuid id PK
    uuid fund_id FK
    text provider_txn_id UK
    bigint amount
    text content
    timestamptz booked_at
    text match_status "matched|unmatched|manual|ignored"
    jsonb raw
    text direction "in|out"
    uuid assigned_by FK
    text note
  }
  expense_requests {
    uuid id PK
    uuid fund_id FK
    text code UK "EXP-1042"
    text title
    text category
    bigint amount
    text payout_mode "direct_payee|reimburse"
    jsonb beneficiary "tên, ngân hàng, stk masked"
    uuid requested_by FK
    int required_approvals "1|2"
    text status "draft|pending|approved|rejected|cancelled|paid"
    timestamptz paid_at
    uuid paid_entry_id FK
    uuid session_id FK
    uuid[] receipt_media_ids
    uuid payout_receipt_media_id
    text reject_reason_code
    uuid copied_from_id FK
  }
  expense_approvals {
    uuid id PK
    uuid expense_request_id FK
    uuid approver_id FK
    int step "1|2"
    text decision "approve|reject"
    text note
    uuid step_up_id FK
  }
  fund_holds {
    uuid id PK
    uuid fund_id FK
    uuid session_id FK "hoặc"
    uuid expense_request_id FK "đúng 1 trong 2"
    text reason
    bigint amount "670000"
    text status "active|released|consumed"
  }
  grace_period_charges {
    uuid grace_period_id PK,FK
    uuid charge_id PK,FK
  }
```

## 9. Cộng đồng, mời, thông báo, gói Pro, kiểm toán
```mermaid
erDiagram
  clubs ||--o{ posts : ""
  posts ||--o{ post_media : ""
  posts ||--o{ comments : ""
  comments ||--o{ comments : "trả lời 1 cấp"
  posts ||--o{ post_tags : ""
  users ||--o{ reactions : ""
  invites ||--o{ invite_redemptions : ""
  users ||--o{ notifications : ""
  clubs ||--o{ subscriptions : ""
  subscriptions ||--o{ billing_events : ""
  clubs ||--o{ audit_logs : ""
  users ||--o{ step_up_challenges : ""
  posts {
    uuid id PK
    uuid club_id FK
    uuid author_id FK
    text type "moment|announcement|find_partner|qa"
    text body
    bool pinned
    uuid match_id FK
    uuid venue_id FK
    text status "published|hidden|deleted"
    int reaction_count "cache"
    int comment_count "cache"
    timestamptz deleted_at
    text visibility "club|public"
    bool allow_comments
    timestamptz pinned_until
    uuid session_id FK
    bool notify_members
    timestamptz pinned_at
    uuid pinned_by FK
    timestamptz edited_at
    text hidden_reason
    uuid hidden_by FK
    bool auto_hidden
  }
  post_media {
    uuid id PK
    uuid post_id FK "NULL tới khi gắn bài"
    uuid uploader_id FK
    uuid club_id FK
    text purpose "post|avatar"
    text kind "image|video"
    text mime
    bigint size_bytes
    text sha256
    text storage_key
    text display_key
    text small_key
    text hls_key
    text thumbnail_key
    int width
    int height
    int duration_ms
    int parts "multipart 8 MB"
    timestamptz upload_expires_at
    numeric moderation_score
    text failure_reason
    int sort_order
    text status "uploading|processing|ready|failed"
  }
  post_tags {
    uuid post_id PK,FK
    uuid user_id PK,FK
  }
  comments {
    uuid id PK
    uuid post_id FK
    uuid parent_id FK "nullable"
    uuid author_id FK
    text body
    text status "published|hidden"
    int reaction_count "cache"
    int reply_count "cache"
    timestamptz edited_at
    timestamptz deleted_at
  }
  reactions {
    uuid user_id PK,FK
    text target_type PK "post|comment"
    uuid target_id PK
    text kind "like|fire|shuttle|haha"
  }
  invites {
    uuid id PK
    text code UK "6 ký tự"
    text target_type "session|club"
    uuid target_id
    date occurrence_date "buổi lặp lại"
    uuid created_by FK
    text audience "club_members|members_and_guests|public"
    bool requires_approval
    int elo_min
    int elo_max
    int max_uses
    int uses
    int scans
    timestamptz expires_at
    timestamptz revoked_at
  }
  invite_redemptions {
    uuid id PK
    uuid invite_id FK
    uuid user_id FK "nullable = lượt quét ẩn danh"
    text result "scanned|registered|waitlisted|requested|joined|already_member|rejected_elo|rejected_debt|rejected_full|expired|revoked"
  }
  notifications {
    uuid id PK
    uuid user_id FK
    text category "session|match|fund|club|social|system"
    text type "session_reminder|expense_approved|join_request|…"
    text title
    text body
    jsonb data "deep link, actions"
    timestamptz read_at
    timestamptz pushed_at
    uuid club_id FK
    text priority "high|normal|low"
    text collapse_key
    text dedupe_key UK
    text action_state "pending|done|expired"
    uuid actor_id FK "nullable, F11 §6.4"
    timestamptz expires_at "nullable, F11 §6.4"
    timestamptz created_at
  }
  subscriptions {
    uuid id PK
    uuid club_id FK
    uuid purchaser_id FK
    text store "google_play|app_store"
    text product_id "club_pro_yearly"
    text purchase_token_hash UK
    text status "pending|trialing|active|grace|on_hold|paused|canceled|expired"
    timestamptz trial_ends_at
    timestamptz current_period_end
    bool auto_renew
    text base_plan_id "monthly|yearly"
    text offer_id "trial-30d"
    uuid app_account_token "gắn club_id"
  }
  billing_events {
    uuid id PK
    uuid subscription_id FK
    text source "rtdn|asn|verify"
    text event_type
    jsonb payload
  }
  audit_logs {
    uuid id PK
    uuid club_id FK
    uuid actor_id FK
    text action "role.grant|limit.change|expense.approve|invite.regenerate|…"
    text target_type
    uuid target_id
    jsonb before
    jsonb after
    text auth_method "biometric+otp|biometric|otp|system"
    text device
    inet ip
    bytea prev_hash
    bytea hash
    bigint seq "theo club_id"
    uuid step_up_id FK
  }
  step_up_challenges {
    uuid id PK
    uuid user_id FK
    text purpose
    text method "biometric|otp"
    text status "pending|passed|failed|expired"
    timestamptz expires_at
    uuid club_id FK
    bytea payload_hash "ràng buộc đúng hành động"
    int attempts
    timestamptz consumed_at
  }
  clubs ||--o{ audit_checkpoints : "ký theo ngày"
  audit_checkpoints {
    uuid id PK
    uuid club_id FK
    bigint from_seq
    bigint to_seq
    bytea merkle_root
    bytea signature
    text key_id
  }
```

---

## 10. Enum
| Enum | Giá trị | Ghi chú |
|---|---|---|
| `club_role` | `chairman`, `treasurer`, `pro_committee`, `member` | Có đúng **1** `chairman` đang hoạt động trên mỗi CLB; **mỗi thành viên có 1 vai trò đang hiệu lực** (I-15) |
| `club_join_mode` | `open`, `approval`, `invite_only` | |
| `session_status` | `draft → open → full ⇄ open → closed → ongoing → finished → settled`, cùng `cancelled` | `full` hoặc `open` do slot tự suy ra; `closed` khi hết hạn đăng ký |
| `registration_status` | `pending_approval`, `registered`, `waitlisted`, `checked_in`, `no_show`, `cancelled` | |
| `match_status` | `scheduled → live ⇄ paused → finished → confirmed`, cùng `disputed`, `void` | Elo chỉ tính khi `confirmed` và `is_ranked` |
| `event_type` | `MS`, `WS`, `MD`, `WD`, `XD` | Đơn nam, đơn nữ, đôi nam, đôi nữ, đôi nam nữ |
| `charge_status` | `open`, `partially_paid`, `paid`, `waived`, `written_off` | |
| `expense_status` | `draft → pending → approved → paid`, cùng `rejected`, `cancelled` | |
| `payment_intent_status` | `pending`, `paid`, `expired`, `cancelled`, `mismatch` | `mismatch` = số tiền về khác số tiền yêu cầu |
| `subscription_status` | `pending`, `trialing`, `active`, `grace`, `on_hold`, `paused`, `canceled`, `expired` | Ánh xạ theo trạng thái của Google Play |
| `reaction_kind` | `like` 👍, `fire` 🔥, `shuttle` 🏸, `haha` 😂 | |
| `post_type` | `moment`, `announcement`, `find_partner`, `qa` | |
| `invite_target` | `session`, `club` | |
| `audience` | `club_members`, `members_and_guests`, `public` | Dùng chung cho `sessions.audience` và `invites.audience` |
| `ledger_account_type` | `bank`, `member_receivable`, `member_credit`, `expense`, `income_dues`, `income_session`, `income_other`, `subsidy`, `equity` | `equity` dùng cho số dư đầu kỳ |
| `audit_auth_method` | `biometric+otp`, `biometric`, `otp`, `system` | App không có mật khẩu |

## 11. Ràng buộc, index và bất biến
| # | Quy tắc | Cài đặt |
|---|---|---|
| I-01 | Mỗi CLB có đúng 1 Chủ nhiệm đang hoạt động | Partial unique `club_member_roles(club_id via member) WHERE role='chairman' AND revoked_at IS NULL`. Cài bằng cột `club_id` denormalized cùng unique index |
| I-02 | Mỗi user có tối đa 1 CLB chính | `UNIQUE (user_id) WHERE is_primary AND status='active'` trên `club_members` |
| I-03 | Không đặt trùng sân | `EXCLUDE USING gist (court_id WITH =, period WITH &&) WHERE status IN ('held','confirmed')` trên `bookings` |
| I-04 | Không vượt số slot | Đăng ký trong transaction có `SELECT … FOR UPDATE` trên `sessions`. Thêm `UNIQUE (session_id, slot_no) WHERE status IN ('registered','checked_in')` và `UNIQUE (session_id, user_id) WHERE status <> 'cancelled'` |
| I-05 | Bút toán luôn cân bằng | Deferred constraint trigger: `SUM(postings.amount) = 0` theo `entry_id`. Cấm UPDATE và DELETE |
| I-06 | Nội dung chuyển khoản là duy nhất | `UNIQUE (transfer_content)` trên `payment_intents`; mã 6 ký tự lấy từ bảng 32 ký tự |
| I-07 | Không nhận trùng giao dịch ngân hàng | `UNIQUE (provider_txn_id)` trên `bank_transactions` (webhook idempotent) |
| I-08 | Người tạo phiếu chi không được tự duyệt | Kiểm tra ở service; thêm `CHECK` qua trigger so sánh `approver_id <> requested_by` |
| I-09 | Sự kiện điểm idempotent khi đồng bộ offline | `UNIQUE (match_id, client_event_id)` và `UNIQUE (match_id, seq)` |
| I-10 | Mã mời là duy nhất | `UNIQUE (code)`; tra mã có rate-limit 10 lần mỗi phút theo IP |
| I-11 | Mỗi user chỉ có 1 cảm xúc trên một đối tượng | PK `(user_id, target_type, target_id)` trên `reactions` |
| I-12 | Audit chỉ ghi thêm | REVOKE UPDATE, DELETE. `hash = sha256(prev_hash ‖ canonical_json(row))`, có checkpoint ký theo ngày |
| I-13 | Mỗi user có 1 rating trên một mùa | `UNIQUE (user_id, season_id)` trên `player_ratings` |
| I-14 | Mỗi đội xác nhận 1 lần | PK `(match_id, team)` trên `match_confirmations` |
| I-15 | Mỗi thành viên có 1 vai trò đang hiệu lực | `UNIQUE (club_member_id) WHERE revoked_at IS NULL` trên `club_member_roles` |
| I-16 | Mỗi buổi có tối đa 1 khoản tạm giữ đang hoạt động; mỗi khoản tạm giữ gắn đúng 1 nguồn | `UNIQUE (session_id) WHERE status='active'`; `CHECK (num_nonnulls(session_id, expense_request_id) = 1)` trên `fund_holds` |
| I-17 | Quỹ tháng không phát sinh trùng | `UNIQUE (fund_id, user_id, kind, period) WHERE kind='monthly_dues'` trên `charges` |
| I-18 | Mỗi mùa giải chỉ có 1 mùa hiện tại | `UNIQUE (is_current) WHERE is_current` trên `seasons` |
| I-19 | Mỗi CLB có tối đa 1 gói còn hiệu lực | `UNIQUE (club_id) WHERE status IN ('pending','trialing','active','grace','on_hold','paused')` trên `subscriptions` |
| I-20 | Mỗi người đánh giá một sân 1 lần | `UNIQUE (venue_id, user_id)` trên `venue_reviews` |
| I-21 | Thông báo không gửi trùng | `UNIQUE (dedupe_key)` trên `notifications` (khi khác NULL) |
| I-22 | Bước xác thực lại chỉ dùng được 1 lần cho đúng hành động | `consumed_at` set đúng 1 lần; `payload_hash` phải khớp hash của request |

**Index chính:**
- `venues USING gist(location)`: tìm sân gần nhất bằng `ST_DWithin`.
- `pg_trgm` trên `clubs.name`, `player_profiles.display_name`, `venues.name`: tìm kiếm mờ, không phân biệt dấu (kết hợp `unaccent`).
- `sessions (club_id, start_at)`, `sessions (status, start_at) WHERE audience <> 'club_members'`: kèo mở.
- `session_registrations (user_id, status)`, `charges (fund_id, user_id, status)`, `notifications (user_id, read_at, created_at DESC)`, `rating_events (user_id, created_at DESC)`, `audit_logs (club_id, seq)`.

## 12. Số liệu dẫn xuất (không lưu, hoặc chỉ lưu cache)
| Số liệu | Công thức |
|---|---|
| Số dư quỹ | Tổng `postings` của tài khoản `bank` thuộc quỹ. Lưu cache ở `funds.balance_cache`, cập nhật bằng trigger |
| Tạm giữ | Tổng `fund_holds.amount WHERE status='active'` |
| Khả dụng | Số dư − tạm giữ |
| Nợ của một thành viên | Tổng `charges.amount − paid_amount − waived_amount WHERE status IN ('open','partially_paid')` |
| `club_members.standing` | `restricted` khi (nợ quá `restrict_after_months_overdue` tháng **hoặc** nợ lớn hơn `restrict_debt_over`) **và** không có `grace_periods` đang hiệu lực. Một khoản bị tính là quá hạn khi đã qua `due_date` (mặc định ngày `dues_due_day` = 25 của tháng) |
| Hạng | Tra `tier_definitions` theo `player_ratings.rating` |
| Phí buổi / người | `(Σ session_expenses − fund_subsidy) / số người tính phí`. Số người tính phí là số người đã check-in (`cost_split='equal_checked_in'`). Làm tròn lên bội số 1.000 ₫; phần dư ghi vào quỹ |
| Xác suất thắng của A | `1 / (1 + 10^((elo_B_tb − elo_A_tb)/400))`, với elo_tb là trung bình Elo của các thành viên trong đội |
| Elo sau trận | `R' = R + K·(S − E)`, K = 32, S ∈ {1, 0}. Áp dụng cho từng người theo E của đội mình. K cố định = 32 cho mọi trận xếp hạng (CANON). Trong 5 trận đầu (`provisional_left > 0`), Elo được gắn nhãn "tạm" và không hiện trên BXH |

## 13. Ánh xạ sang SQLAlchemy (`badmintonhub-be/app/models/`)
`identity.py` (users, user_identities, auth_sessions, devices, otp_challenges, email_suppressions, user_consents, data_export_requests) · `profile.py` · `rating.py` · `club.py` · `venue.py` · `session.py` · `match.py` · `fund.py` · `social.py` · `invite.py` · `notification.py` · `billing.py` · `audit.py`.

Mỗi file tương ứng với một domain ở trên, kèm schema Pydantic cùng tên trong `app/schemas/`.

## 14. Lịch sử thay đổi
| Phiên bản | Ngày | Thay đổi |
|---|---|---|
| 1.0 | 19/11/2026 | Bản đầu: khoảng 55 bảng, 9 domain |
| 1.1 | 20/11/2026 | Gộp các đề xuất từ F01–F12. **Bảng mới (7):** `user_consents`, `data_export_requests`, `leaderboard_snapshots`, `club_ownership_transfers`, `grace_period_charges`, `audit_checkpoints`, cùng extension `unaccent`. **Cột mới** ở 30 bảng: phiên và thiết bị (xoay vòng refresh token, khoá thiết bị cho step-up), OTP theo mục đích, xoá tài khoản 72 giờ, `club_member_roles.club_id`, override quyền có hạn, buổi (huỷ miễn phí theo buổi, Elo mặc định, tất toán), khách không tài khoản, undo điểm, khoá ghi điểm, quỹ (miễn giảm, chứng từ, webhook), ân hạn nhiều khoản, thông báo (ưu tiên, gom nhóm, chống trùng), bài viết (hiển thị, ghim có hạn), gói (trạng thái `pending`, base plan, offer). **Enum:** thống nhất `audience` (`public`), bỏ `holds` và thêm `equity` và `income_other` cho tài khoản sổ, thêm `match_void`, `session_penalty`, `switch_ends`; `auth_method` bỏ `password`. **Bất biến mới:** I-15 đến I-22 |
| 1.15 | 09/12/2026 | Hiện thực F09 bảng tin + media (migration **0020**, sau `0019`): bảng `posts`, `post_media`, `post_tags`, `comments`, `reactions`, `reports` (bảng §2 do F09 tạo trước F02). Áp dụng đề xuất F09 §6.1 P-01…P-08: `posts` thêm `visibility`, `edited_at`, `allow_comments`, `notify_members`, `pinned_at`, `pinned_by`, `pinned_until`, `session_id`, cùng `hidden_reason`, `hidden_note`, `hidden_by`, `hidden_at`, `auto_hidden` (UC-09-06 A2, BR-09-24); `post_media` thêm `uploader_id`, `club_id`, `purpose` (`post`/`avatar`: ảnh đại diện F02 đi chung luồng upload), `mime`, `size_bytes`, `sha256`, `display_key`, `small_key`, `hls_key`, `thumbnail_key`, `parts`, `upload_expires_at`, `moderation_score`, `failure_reason`, `sort_order`, `processed_at`, `post_id` nullable; `comments` thêm `status`, `reaction_count`, `reply_count`, `edited_at`, `hidden_reason`, `hidden_by`; `reports` thêm `club_id`, `resolution`, `moderation_score`, `reporter_id` nullable (báo cáo `auto` của bộ lọc), unique `(reporter_id, target_type, target_id)` khi có người báo cáo. Chỉ mục: `posts (club_id, status, created_at DESC, id DESC)`, `(club_id, pinned_at DESC) WHERE pinned`, bài công khai, `comments (post_id, parent_id, created_at)`, `reactions (target_type, target_id, kind)`, `post_media` mồ côi (`WHERE post_id IS NULL AND purpose='post'`). Đếm `reaction_count`/`comment_count` cập nhật trong service (UPDATE … + 1), không dùng trigger. |
| 1.14 | 09/12/2026 | Hiện thực F07 đặt sân (migration **0019**, sau `0018`): bảng `pricing_rules`, `bookings`, `club_court_holds`, `venue_reviews`, `venue_bookmarks` (D-07-05). `bookings` lưu `start_at`/`end_at` và `period` là cột **generated** `tstzrange(start_at, end_at, '[)')` để ràng buộc I-03 `ex_bookings_court_period EXCLUDE USING gist (court_id WITH =, period WITH &&) WHERE status IN ('held','confirmed')` chạy trên nó; thêm `group_id` (một lần `POST /bookings`, xác nhận / huỷ theo nhóm), `venue_id`, `club_court_hold_id`, `price_base`, `discount_amount` (D-07-01), `confirmed_at`, `cancelled_at`, `cancelled_by`; chỉ mục `(booked_by, status) WHERE status = 'held'` (D-07-08). `club_court_holds` thêm `venue_id`, `created_by` (D-07-02), `generated_until` (job sinh tiếp); `status` chỉ `active|ended`. `venue_reviews` có `tags` và `UNIQUE (venue_id, user_id)` (D-07-03, I-20). `venues` thêm `status` (D-07-07) và `rating_base` (phân bố sao nhập sẵn, `rating_avg`/`review_count` = AVG/COUNT trên cả hai). FK `session_courts.booking_id → bookings` (ON DELETE SET NULL). Seed CANON: Tân Phong, Thần Sơn, Rạch Miễu là đối tác; `pricing_rules` theo giá CANON (cao điểm Tân Phong 17–22h) |
| 1.12 | 26/11/2026 | Nhắc lịch `session_reminder` (F05 UC-05-11, migration **0017**, sau `0016`): `session_registrations.reminded_start_at` (timestamptz, nullable) ghi `start_at` mà lượt đăng ký đã được nhắc. Job `session_reminders` chỉ nhắc khi cột này khác `sessions.start_at`, nên chạy lại không nhắc trùng (BR-05-28), xoá thông báo không làm gửi lại, buổi đổi giờ thì nhắc lại theo giờ mới. `notifications` không đổi cột: collapse-update (BR-11-04) cập nhật tại chỗ bản ghi chưa đọc cùng `(user_id, collapse_key)` (dùng chỉ mục `ix_notifications_collapse` sẵn có), `dedupe_key` của bản ghi đổi sang khoá của thông báo mới |
| 1.13 | 26/11/2026 | Xoay secret webhook ngân hàng (F08 BR-08-14, migration **0018**, sau `0017`): `funds` thêm `webhook_secret_prev_enc` (text, nullable, mã hoá như `webhook_secret_enc`) và `webhook_secret_prev_expires_at` (timestamptz, nullable). Secret cũ được chấp nhận song song tới thời điểm này (24 giờ sau khi xoay); đổi nhà cung cấp hoặc tắt webhook thì cả hai cột về NULL |
| 1.11 | 24/11/2026 | Hiện thực Sprint 6 (migration **0016**, sau `0015`): bảng `notifications` thêm `actor_id`, `expires_at` (F11 §6.4), `created_at` và **`push_due_at`** (push đang chờ: `pushed_at IS NULL AND push_due_at IS NOT NULL`; hoãn tới hết giờ yên lặng thì dời `push_due_at`, quyết định xong thì xoá); `action_state` thành text tự do 16 ký tự (kết quả hành động: approved, rejected, accepted, …); chỉ mục `(user_id, read_at, created_at DESC)`, `(user_id, category, created_at DESC)`, `(collapse_key) WHERE read_at IS NULL AND collapse_key IS NOT NULL`, `(push_due_at) WHERE pushed_at IS NULL AND push_due_at IS NOT NULL`, `(created_at)`. Bảng `user_blocks` được tạo (đọc bởi BR-11-10; endpoint chặn làm ở Sprint 10). Giờ yên lặng nằm trong `user_settings.notify.quiet_hours{enabled,start,end}`, token push và múi giờ dùng sẵn `devices`. |
| 1.10 | 23/11/2026 | Đăng nhập email + mật khẩu (F01 UC-01-10, UC-01-11, quyết định PO; migration **0015**, sau `0014`): thêm lại `users.password_hash` (text, nullable, argon2id; NULL = chưa đặt mật khẩu) và `users.password_changed_at` (timestamptz, nullable); `otp_challenges.purpose` thêm `reset_password` (quên mật khẩu; challenge mồi cho email không có tài khoản có `user_id` NULL). Đăng ký vẫn qua email OTP. Xoá tài khoản (T0) xoá luôn `password_hash` |
| 1.9 | 23/11/2026 | Đăng nhập email + OTP (F01 UC-01-08, migration **0014**): `otp_challenges` thêm `email` (nullable), `phone_e164` thành nullable, CHECK đúng một trong hai (`num_nonnulls(phone_e164, email) = 1`) và `channel='email'` ⇔ có `email`; `channel` thêm `email`; cột `status` (`pending`/`verified`/`failed`/`cancelled`, mã mới huỷ mã cũ) thay cho trạng thái chỉ suy ra từ cột; theo dõi gửi nền `delivery_status` (`queued`/`sent`/`delivery_failed`), `provider`, `provider_message_id`; `purpose` thêm `link_email`; index `(email, created_at)`. `user_identities.provider` thêm `email` (`provider_uid` = email chuẩn hoá). Bảng mới `email_suppressions` (bounce cứng / bị báo spam, chặn gửi 30 ngày). Email vẫn là `varchar` chữ thường thay cho `citext` |
| 1.8 | 23/11/2026 | Hiện thực Sprint 5 trận đấu (migration **0013**, sau `0012` của auth): 5 bảng §7 kèm D-06-01…04, D-06-06; FK `rating_events.match_id`. **Cột thêm so với §7/§3:** `matches.created_by` (người tạo), `matches.last_seq` (seq client cuối cùng đã nhận, kiểm tra nhanh `SEQ_GAP`), `matches.confirmed_at` (cửa sổ huỷ 7 ngày, UC-06-05 A1), `matches.void_reason`; `rating_events.provisional_used` (dòng `match` đã tiêu 1 trận tạm, để `match_void` trả lại đúng `provisional_left`). **Ràng buộc:** `uq_matches_session_court_live` (BR-06-03: 1 trận `live`/`paused` mỗi sân của buổi); I-09 cài là `UNIQUE (match_id, client_event_id)` và `UNIQUE (match_id, seq) WHERE kind NOT IN ('switch_ends','game_end','match_end')` — các dòng dẫn xuất do server sinh lặp lại `seq` của sự kiện gây ra chúng và không có `client_event_id`; `uq_rating_events_match_user (match_id, user_id, reason) WHERE reason IN ('match','match_void')` (Elo idempotent, UC-06-06 E1); trigger `score_events_append_only` (BR-06-08). `match_confirmations` thêm `created_at`/`updated_at`. Tự xác nhận / BCM xác nhận thay không chèn dòng cho đội im lặng (I-14 giữ nguyên `method tap|qr`) |
| 1.7 | 23/11/2026 | Migration **0012** (phạm vi đăng nhập mới: SĐT + OTP, Google, Facebook): bỏ `users.password_hash` (bỏ email + mật khẩu của bản 1.2), bỏ `user_identities.provider_refresh_token_enc` (chỉ dùng thu hồi token Apple), `user_identities.provider` chỉ còn `phone`, `google`, `facebook` (xoá danh tính `apple`) |
| 1.6 | 22/11/2026 | Hiện thực Sprint 4 quỹ (migration **0011**): 12 bảng quỹ theo §8 cùng trigger `ledger_check_balance`/`ledger_check_entry` (deferred, I-05), `ledger_immutable`, `fund_balance_cache`, `fund_held_cache`; mỗi CLB có sẵn 1 `funds`. **Cột thêm so với §8:** `funds` thêm `account_no_hash` (HMAC số TK để webhook tìm quỹ mà không giải mã), `bank_linked_at`, `opening_balance_at`, `expense_seq` (cấp mã `EXP-xxxx`); `ledger_accounts` UNIQUE `(fund_id, type, user_id, category)` NULLS NOT DISTINCT; `journal_entries` thêm `allocations` (charge_id → số tiền, để đảo bút toán mở lại đúng khoản) và `created_at`; `charges` thêm `title`, `created_by`; `payment_intents` thêm `code` (UNIQUE), `paid_at`, `cancelled_at`; `bank_transactions` thêm `provider`, `processed_at`, `attempts` (xử lý lại khi lỗi), `user_id`, `entry_id`, `flags` (late, duplicate, ambiguous…), `proof_media_id`; `expense_requests` thêm `description`, `submitted_at`, `decided_at`, `paid_by`; `expense_approvals` thêm `approver_role`, `reason_code`; `fund_holds` thêm `closed_at`; `grace_periods` thêm `note`, `guarantor_charge_id`, `closed_at` |
| 1.5 | 22/11/2026 | Migration **0010**: `sessions.changed_at` (lần cuối đổi giờ/sân/sân con; mở cửa sổ huỷ miễn phí 24 giờ, BR-05-15) |
| 1.4 | 22/11/2026 | Hiện thực Sprint 2–3 (migration **0005–0009**): `venues` thêm `price_regular`, `price_peak` (giá CANON, dùng ước tính phí buổi tới khi có `pricing_rules`); `clubs` thêm `version` (If-Match) và ràng buộc `invite_only ⇒ NOT listed` (BR-03-07); `club_join_requests` thêm `reject_reason`, `share_reason`; `sessions` thêm `occurrence_date` (UNIQUE cùng `series_id`), `version`; `session_series` thêm `materialized_until`, `created_by`; `audit_logs.auth_method` thêm `none`; `audit_logs` có trigger `audit_chain` (seq, prev_hash, hash) và `audit_immutable` (chặn UPDATE/DELETE) |
| 1.3 | 22/11/2026 | Hiện thực Sprint 0–1 (migration **0001–0004**, thay cho `0001` cũ của bản 1.2): `auth_sessions.device_id`; `devices.platform` thêm `web` (Flutter web khi dev); `otp_challenges.purpose` thêm `link_account` (OTP SĐT trước khi gắn Google/Apple vào tài khoản có SĐT, BR-01-10 dòng 4); `user_identities` thêm `UNIQUE (user_id, provider)` (BR-01-11); `player_profiles` thêm `needs_rating_review` (BR-01-18), `onboarding_completed_at`, `onboarding_club_choice` (phễu bước 3); `rating_events.reason` thêm `self_assessed`; `step_up_challenges` làm sớm (cần cho xoá tài khoản, gỡ danh tính) và thêm `otp_challenge_id`, `token_hash`, `token_expires_at`; FK `club_id` thêm ở migration CLB. Email vẫn lưu `varchar` chữ thường thay cho `citext` |
| 1.2 | 22/11/2026 | Auth email + Facebook (ngoài phạm vi ban đầu của F01, theo yêu cầu): thêm `users.password_hash`, `users.full_name`, `users.avatar_url`; `user_identities.provider` thêm `facebook`. Migration `0001`. `auth_sessions` triển khai trước (chưa có `device_id`) |
