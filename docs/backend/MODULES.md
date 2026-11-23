# Các module backend

> Mỗi module nằm trong `app/services/<module>/`, có router riêng ở `app/api/v1/`, và model theo domain ở `app/models/`.
> **Quy tắc ranh giới:** module chỉ ghi vào bảng mình sở hữu. Muốn đọc hoặc ghi dữ liệu của module khác thì gọi service công khai của module đó, hoặc nghe sự kiện.

## 0. Bản đồ module
| # | Module | Đặc tả | Giai đoạn | Bảng sở hữu | Service chính |
|---|---|---|---|---|---|
| M1 | `identity` | F01 | P0 | `users`, `user_identities`, `auth_sessions`, `devices`, `otp_challenges`, `email_suppressions`, `user_consents` | `AuthService`, `OtpService`, `DeviceService` |
| M2 | `profile` | F02 | P0 | `player_profiles`, `user_settings`, `user_blocks`, `reports`, `data_export_requests` | `ProfileService`, `PrivacyService`, `AccountDeletionService` |
| M3 | `rating` | F02, F06 | P0 | `seasons`, `player_ratings`, `rating_events`, `tier_definitions`, `badges`, `user_badges`, `leaderboard_snapshots` | `EloService`, `LeaderboardService`, `BadgeService` |
| M4 | `clubs` | F03 | P0 | `clubs`, `club_members`, `club_schedules`, `club_join_requests`, `club_invitations`, `club_ownership_transfers` | `ClubService`, `MembershipService`, `JoinRequestService` |
| M5 | `rbac` | F04 | P0 (lõi) / P1 (nâng cao) | `club_member_roles`, `member_permission_overrides`, `step_up_challenges`, `audit_logs`, `audit_checkpoints` | `PermissionService`, `RoleService`, `StepUpService`, `AuditService` |
| M6 | `sessions` | F05 | P0 | `sessions`, `session_series`, `session_courts`, `session_registrations`, `session_expenses` | `SessionService`, `RegistrationService`, `WaitlistService`, `CheckInService`, `SettlementService` |
| M7 | `matches` | F06 | P0 | `matches`, `match_participants`, `match_games`, `score_events`, `match_confirmations` | `MatchService`, `PairingService`, `ScoringEngine`, `ConfirmationService` |
| M8 | `venues` | F07 | P0 (venue/court) / P1 (đặt sân) | `venues`, `courts`, `pricing_rules`, `bookings`, `club_court_holds`, `venue_reviews` | `VenueService`, `PricingService`, `BookingService`, `ReviewService` |
| M9 | `fund` | F08 | P0 | `funds`, `ledger_accounts`, `journal_entries`, `postings`, `charges`, `grace_periods`, `grace_period_charges`, `payment_intents`, `bank_transactions`, `expense_requests`, `expense_approvals`, `fund_holds`, `club_finance_policies` | `LedgerService`, `ChargeService`, `TopupService`, `ReconciliationService`, `ExpenseService`, `DebtService` |
| M10 | `social` | F09 | P1 | `posts`, `post_media`, `post_tags`, `comments`, `reactions` | `PostService`, `CommentService`, `ReactionService`, `ModerationService` |
| M11 | `invites` | F10 | P0 | `invites`, `invite_redemptions` | `InviteService`, `CodeGenerator` |
| M12 | `notifications` | F11 | P0 | `notifications` | `NotificationService`, `PushDispatcher`, `QuietHoursPolicy` |
| M13 | `search` | F11 | P1 | *(không có bảng, dùng index của các bảng khác)* | `SearchService` |
| M14 | `billing` | F12 | P1 | `subscriptions`, `billing_events` | `SubscriptionService`, `EntitlementService`, `GooglePlayVerifier`, `AppStoreVerifier` |
| — | `media` (hạ tầng) | F02, F08, F09 | P0 (ảnh) / P1 (video) | *(`post_media` thuộc social; ảnh đại diện và chứng từ ghi vào cột của bảng sở hữu)* | `MediaService` (presign, xác minh, transcode) |
| — | `platform` (hạ tầng) | — | P0 | `outbox_events`, `idempotency_keys` | `OutboxRelay`, `IdempotencyStore` |

```mermaid
flowchart TB
  identity --> profile --> rating
  clubs --> rbac
  clubs --> fund
  sessions --> clubs
  sessions --> venues
  sessions --> fund
  matches --> sessions
  matches -. MatchConfirmed .-> rating
  invites --> clubs
  invites --> sessions
  social --> clubs
  billing -. PlanChanged .-> rbac
  fund -. StandingChanged .-> rbac
  notifications:::bus
  classDef bus fill:#FFF4D1,stroke:#C98A00
```
Mũi tên liền là gọi service đồng bộ. Mũi tên đứt là sự kiện qua outbox. Module `notifications` nghe sự kiện của mọi module.

---

## M1 · identity (F01)
- **Trách nhiệm:**
  - Đăng nhập bằng OTP, Google, Facebook; hợp nhất danh tính khi trùng.
  - Phiên làm việc và xoay vòng refresh token; thiết bị và push token; ghi nhận đồng ý điều khoản.
- **Hàm chính:**
  - `OtpService.request(phone, channel, purpose)`: rate-limit, sinh mã 6 số, lưu `code_hash`, gửi qua `integrations.sms` hoặc `zalo`. Hiệu lực 5 phút; được gửi lại sau 60 giây; tối đa 5 lần nhập sai.
  - `OtpService.verify(phone, code)` → `AuthService.login_or_register(identity)` → `(user, is_new)`.
  - `AuthService.social_login(provider, id_token)`: kiểm token Google hoặc Facebook (access token hoặc Limited Login JWT), map sang `user_identities`. Nếu trùng email hoặc SĐT đã xác minh thì hợp nhất (BR-01-10).
  - `AuthService.refresh(refresh_token)`: xoay token; phát hiện token cũ bị dùng lại thì thu hồi cả phiên.
  - `AuthService.revoke(session_id | all)`, `DeviceService.upsert(installation_id, push_token, platform, tz, locale, public_key)`.
- **Sự kiện phát:** `UserRegistered`, `UserLoggedIn`, `SessionRevoked`.
- **Job:** `otp_cleanup`, `auth_session_purge`.

## M2 · profile (F02)
- **Trách nhiệm:** hồ sơ, onboarding, cài đặt, quyền riêng tư, chặn và báo cáo, **xoá tài khoản**, xuất dữ liệu cá nhân.
- **Hàm chính:**
  - `ProfileService.complete_onboarding(user, payload)`: lưu hồ sơ, rồi gọi `EloService.init_rating(user, self_assessed)`.
  - `PrivacyService.can_view(viewer, target, field)`: áp `elo_visibility`, `searchable`, chặn. Repository của các module khác gọi hàm này khi trả dữ liệu người dùng.
  - `AccountDeletionService.request(user)`:
    1. Kiểm tra người dùng không còn giữ vai trò Chủ nhiệm, Thủ quỹ hay Ban chuyên môn ở CLB nào (F02, I-01). Còn giữ thì trả `ROLE_TRANSFER_REQUIRED`.
    2. Đặt `deletion_requested_at` và thu hồi mọi phiên.
    3. Sau 72 giờ, job `account_purge` ẩn danh hoá: xoá PII, đổi tên thành "Người dùng đã xoá", giữ nguyên bút toán quỹ vì đây là nghĩa vụ tài chính của CLB.
- **Sự kiện phát:** `ProfileUpdated`, `UserBlocked`, `AccountDeletionRequested`, `AccountAnonymized`.

## M3 · rating (F02, F06)
- **Hàm chính:**
  - `EloService.expected(team_a, team_b)`: `E_A = 1/(1+10^((avg_B−avg_A)/400))`.
  - `EloService.apply_match(match)`: chỉ chạy khi `match.status='confirmed' and is_ranked`; K=32. Ghi `rating_events` và cập nhật `player_ratings`, idempotent theo `(match_id, user_id)`. Ví dụ CANON: A = 1.396 TB, B = 1.443 TB, E_A = 0,43; nếu A thắng thì Δ = 32 × (1 − 0,43) = **+18**.
  - `EloService.revert_match(match)`: dùng khi trận bị huỷ kết quả; ghi `reason='match_void'`.
  - `EloService.manual_adjust(actor, user, delta, note)`: cần quyền `elo.adjust` và xác thực lại; có ghi audit.
  - `LeaderboardService.club(club_id, period)`: lọc thành viên đang hoạt động, bỏ người còn `provisional_left > 0`, sắp theo `rating`. Kết quả cache 15 phút, tính mũi tên lên/xuống hạng dựa trên `leaderboard_snapshots`.
  - `BadgeService.evaluate(user, event)`: chuỗi thắng, số trận trong tháng…
- **Sự kiện nhận:** `MatchConfirmed`, `MatchVoided`.
- **Sự kiện phát:** `RatingChanged`, `BadgeEarned`.
- **Job:** `leaderboard_snapshot`, `season_rollover`.

## M4 · clubs (F03)
- **Hàm chính:**
  - `ClubService.create(user, payload)`, thực hiện trong một transaction:
    1. tạo `clubs`, `club_finance_policies` mặc định và `funds` (gọi M9);
    2. thêm người tạo vào `club_members` với vai trò `chairman` (gọi M5);
    3. tạo invite CLB (gọi M11).
  - `MembershipService.join(user, club, via_invite)`: chế độ `open` thì vào ngay; `approval` thì tạo `club_join_requests` (hết hạn sau 14 ngày); `invite_only` thì bắt buộc có mã. Áp giới hạn của gói (gọi M14 `EntitlementService.member_limit`).
  - `JoinRequestService.approve/reject(actor, request)`: cần quyền `members.approve`.
  - `MembershipService.leave/remove/ban`, `set_primary(user, club)` (I-02).
  - `ClubService.transfer_ownership(...)`: tạo `club_ownership_transfers`; người nhận chấp nhận trong 72 giờ; có xác thực lại.
- **Sự kiện phát:** `MemberJoined`, `MemberLeft`, `JoinRequested`, `JoinDecided`, `OwnershipTransferred`.

## M5 · rbac (F04)
- **Hàm chính:**
  - `PermissionService.context(user, club)`, `PermissionService.check(ctx, perm)`. Thứ tự kiểm tra và cache xem ARCHITECTURE §5.
  - `RoleService.grant/revoke(actor, member, role, scope)`, với các bất biến:
    - mỗi CLB có 1 Chủ nhiệm (I-01);
    - mỗi thành viên có 1 vai trò (I-15);
    - thành viên đang nợ thì không được nhận vai trò quản trị.
  - `StepUpService.begin(user, purpose, payload_hash)`, `.complete(challenge, signature | otp)`, `.consume(token, payload_hash)`.
  - `AuditService.record(club, actor, action, target, before, after, step_up)`: ghi thêm vào `audit_logs`; trigger tính hash. `AuditService.verify_chain(club, from_seq, to_seq)`, `checkpoint(club)`.
- **Danh sách action bắt buộc ghi audit:** xem F04. Gồm vai trò, hạn mức, override, duyệt/từ chối/chi phiếu chi, đảo bút toán, miễn nợ, ân hạn, đổi tài khoản nhận, tạo lại hoặc huỷ mã mời, chuyển giao Chủ nhiệm, chỉnh Elo.
- **Sự kiện nhận:** `StandingChanged`, `PlanChanged` (để xoá cache).
- **Sự kiện phát:** `RoleChanged`.
- **Job:** `audit_checkpoint`.

## M6 · sessions (F05)
- **Hàm chính:**
  - `SessionService.create(actor, club, payload)`:
    1. kiểm tra venue và court, booking nếu có (gọi M8);
    2. tính chi phí dự kiến;
    3. tạo `fund_holds` (gọi M9 `LedgerService.hold`) nếu quỹ bù hoặc tạm giữ;
    4. tạo invite buổi (gọi M11).
    Nếu có `rrule` thì tạo `session_series`, và job sinh trước buổi cho 14 ngày tới.
  - `RegistrationService.register(user, session, source, invite)`, theo thứ tự kiểm tra:
    1. trạng thái buổi và hạn đăng ký;
    2. đối tượng được phép (`audience`);
    3. khoảng Elo;
    4. standing (người nợ bị chặn);
    5. nếu còn slot thì `registered` (khoá `FOR UPDATE`), hết slot thì `waitlisted` (FIFO, tối đa 4).
    Trả về các mã lỗi theo bảng F05/F10.
  - `RegistrationService.cancel(user, reg)`: còn hơn `cancel_free_hours` thì miễn phí; huỷ muộn thì có thể phát sinh `session_penalty`. Huỷ xong thì gọi `WaitlistService.promote(session)`.
  - `CheckInService.check_in(user, session, method)`: chỉ mở trong khoảng [start − 60 phút, end]; `geo` thì kiểm `ST_DWithin(venue, point, 300m)` và **không lưu toạ độ**.
  - `SettlementService.settle(actor, session)`:
    - phí mỗi người = ⌈(Σ expenses − subsidy) / số người check-in⌉, làm tròn lên bội số 1.000;
    - tạo `charges` loại `session_fee` cho từng người đã check-in;
    - ghi bút toán quỹ bù (`subsidy`) và phần dư do làm tròn vào quỹ;
    - giải phóng hoặc tiêu thụ `fund_holds`.
    Ví dụ CANON: 520.000 / 8 = 65.000; nếu 7 người thì 75.000, dư 5.000.
- **Sự kiện phát:** `SessionCreated`, `SessionRegistered`, `SessionWaitlisted`, `WaitlistPromoted`, `SessionCancelled`, `CheckedIn`, `SessionSettled`.
- **Job:** `session_materialize_series`, `session_close_registration`, `session_reminders`, `session_mark_no_show`, `session_auto_settle`.

## M7 · matches (F06)
- **Hàm chính:**
  - `PairingService.suggest(session, n_courts)`: chọn người từ "bench" (đã check-in, đang rảnh), ưu tiên người chờ lâu (`waited_turns`), rồi chia đội sao cho |avg_A − avg_B| nhỏ nhất (vét cạn 3 cách chia của 4 người, hoặc tham lam khi đông người).
  - `MatchService.create(actor, session, teams, event_type, is_ranked)`; mặc định `is_ranked` lấy theo `sessions.ranked_default`.
  - `ScoringEngine` là **logic thuần**, có unit test đầy đủ: áp `score_events` theo luật BWF (21 điểm, deuce cách 2, chạm 30 thắng, đổi giao cầu, ô chẵn/lẻ, đổi sân ở game 3 khi một đội đạt 11, nghỉ giữa game); hỗ trợ undo bằng `reverts_seq`. Tính lại trạng thái từ log sự kiện (event sourcing).
  - `MatchService.ingest_events(match, device, events[])`: dùng cho đồng bộ offline; kiểm khoá ghi điểm (`scorer_device_id`); idempotent theo `client_event_id`; phát realtime `match:{id}`.
  - `ConfirmationService.confirm/dispute(user, match, team)`: đủ 2 đội xác nhận thì `confirmed`. Quá `confirm_deadline_at` mà không có khiếu nại thì job tự xác nhận (theo F06).
- **Sự kiện phát:** `MatchStarted`, `ScoreUpdated` (chỉ realtime, không qua outbox), `MatchFinished`, `MatchConfirmed`, `MatchDisputed`, `MatchVoided`.
- **Job:** `match_auto_confirm`.

## M8 · venues (F07)
- **Hàm chính:**
  - `VenueService.search(lat, lng, radius, filters)`: dùng `ST_DWithin(location, point, radius)`, sắp theo khoảng cách hoặc điểm đánh giá.
  - `PricingService.quote(court, period, club?)`: cộng giá theo từng ô 30 phút; giá mỗi ô là `price_per_hour/2` của rule phủ ô đó; áp giảm 10% nếu CLB có `club_court_holds`.
  - `BookingService.hold(user, court, period)`: `status='held'`, `hold_expires_at` sau 10 phút; trùng giờ thì trả `COURT_UNAVAILABLE` (I-03). `confirm(booking)`, `cancel`.
  - `ReviewService.create(user, venue, stars, body)`: chỉ cho người đã check-in ở venue đó (I-20).
- **Sự kiện phát:** `BookingHeld`, `BookingConfirmed`, `BookingExpired`.
- **Job:** `booking_hold_expire`.

## M9 · fund (F08): module quan trọng nhất
- **Bất biến:** tiền chỉ di chuyển qua `LedgerService.post`. Không có endpoint hay service nào cập nhật số dư trực tiếp.
- **Hàm chính:**
  - `LedgerService.post(fund, kind, lines[(account, amount)], ref, memo, actor)`: advisory lock theo fund; kiểm Σ=0 và có ít nhất 2 dòng; trigger cập nhật `balance_cache`.
  - `LedgerService.reverse(entry, actor, step_up)`: tạo bút toán đảo dấu và gắn `reverses_id`.
  - `LedgerService.hold/release/consume(...)`: thao tác trên `fund_holds`.
  - `ChargeService.generate_monthly(club, period)`: idempotent theo I-17; hạn đóng là ngày `dues_due_day`.
  - `TopupService.create_intent(user, fund, amount, allocations)`: sinh `transfer_content = prefix + mã 6 ký tự` (bảng 32 ký tự, I-06); hết hạn sau 15 phút; trả dữ liệu QR theo chuẩn VietQR/EMVCo (mã ngân hàng, STK, số tiền, nội dung).
  - `ReconciliationService.ingest(provider_payload)`:
    1. kiểm chữ ký;
    2. upsert `bank_transactions` (I-07);
    3. tìm intent theo nội dung chuyển khoản (chuẩn hoá: bỏ dấu, viết hoa, gộp khoảng trắng). Các trường hợp: khớp thì ghi bút toán `topup` rồi phân bổ vào các `charges`; lệch số tiền thì đánh dấu `mismatch` và chờ Thủ quỹ xử lý; quá hạn thì `paid_late`; không tìm thấy thì `unmatched`.
  - `ReconciliationService.confirm_manual(actor, bank_txn | evidence)`: Thủ quỹ xác nhận tay.
  - `ExpenseService.create/submit/approve/reject/pay(...)`:
    - số người duyệt cần có: `required_approvals = 2` nếu `amount ≥ dual_approval_threshold` (2.000.000), ngược lại là 1;
    - người tạo không được tự duyệt (I-08);
    - người duyệt phải có `scope.approval_limit` ≥ số tiền, và phải xác thực lại;
    - khi `pay` thì ghi bút toán `expense_payout` kèm biên lai.
  - `DebtService.evaluate_standing(club)`: tính lại `club_members.standing` theo ERD §12, phát sự kiện `StandingChanged`. `grant_grace(actor, member, charges[])`: ân hạn 7 ngày, người bảo lãnh là Chủ nhiệm. `expire_grace()`: chuyển nợ sang người bảo lãnh (chờ quyết định D-05).
- **Sự kiện phát:** `TopupReceived`, `PaymentMismatch`, `ChargeCreated`, `ChargePaid`, `ExpenseSubmitted`, `ExpenseApproved`, `ExpenseRejected`, `ExpensePaid`, `StandingChanged`, `GraceExpiring`.
- **Job:** `dues_generate`, `debt_evaluate_standing`, `grace_expire`, `payment_intent_expire`, `bank_reconcile_retry`, `expense_pending_ttl`.

## M10 · social (F09)
- **Hàm chính:**
  - `PostService.create(actor, club, type, body, media_ids, tags, match_id)`: chỉ đăng được khi mọi media đã `ready`; loại `announcement` cần quyền `feed.announce`.
  - `ReactionService.set(user, target, kind)`: upsert theo I-11, cập nhật số đếm cache.
  - `CommentService.create(user, post, body, parent_id)`: chỉ cho trả lời 1 cấp.
  - `ModerationService.hide(actor, target)`, nhận báo cáo (`reports`).
- **Sự kiện phát:** `PostPublished`, `CommentAdded`, `Mentioned`.

## M11 · invites (F10)
- **Hàm chính:**
  - `CodeGenerator.new()`: 6 ký tự lấy từ `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, dùng `secrets.choice`; thử lại nếu trùng.
  - `InviteService.create(actor, target, settings)`, `regenerate` (huỷ mã cũ ngay), `revoke`.
  - `InviteService.preview(code)`: **công khai**, chỉ trả dữ liệu tối thiểu, có rate-limit; tăng `scans`.
  - `InviteService.accept(user, code)`: nếu là mã buổi thì gọi M6 `register`, nếu là mã CLB thì gọi M4 `join`; ghi `invite_redemptions` với `result` tương ứng.
- **Job:** `invite_expire`.

## M12 · notifications (F11)
- **Hàm chính:**
  - `NotificationService.on_event(event)`: map sự kiện sang loại thông báo và người nhận (khoảng 85 loại, xem F11); áp `user_settings.notify` và chặn; ghi bảng `notifications` (chống trùng theo `dedupe_key`, I-21).
  - `PushDispatcher.send(notification)`: gửi FCM HTTP v1, gom nhóm theo `collapse_key`; `priority=high` cho nhắc lịch và duyệt chi.
  - `QuietHoursPolicy`: trong giờ yên lặng (theo `devices.timezone`) thì hoãn push loại `normal` và `low`, riêng `high` vẫn gửi.
  - `NotificationService.execute_action(user, notification, action)`: thực hiện hành động trong thông báo như duyệt, chấp nhận; gọi lại module gốc và kiểm quyền như bình thường.
- **Job:** `notification_dispatch` (hàng đợi), `notification_purge` (giữ 90 ngày).

## M13 · search (F11)
`SearchService.query(user, q, types, near)`:
- Chạy một CTE cho mỗi loại (venues, players, clubs, sessions), so khớp `f_unaccent(lower(x)) % f_unaccent(lower(q))` (pg_trgm) và xếp theo `similarity`.
- Loại bỏ người có `searchable=false`, người đã chặn, CLB `listed=false`, buổi `audience='club_members'` mà người tìm không phải thành viên.
- Giới hạn 5 kết quả mỗi loại ở chế độ "Tất cả", 20 kết quả khi lọc một loại; phân trang cursor.

## M14 · billing (F12)
- **Hàm chính:**
  - `SubscriptionService.verify_purchase(club, store, token)`: gọi `purchases.subscriptionsv2.get` (Google) hoặc App Store Server API. Ghi `subscriptions` theo I-19 (mỗi CLB 1 gói còn hiệu lực). **Phải acknowledge trong 3 ngày** (Google), quá hạn sẽ bị hoàn tiền tự động.
  - `SubscriptionService.on_store_notification(payload)`: nhận RTDN hoặc ASN v2, cập nhật trạng thái (`trialing`, `active`, `grace`, `on_hold`, `canceled`, `expired`), ghi `billing_events`.
  - `EntitlementService.for_club(club)`: trả `{plan, member_limit, features{…}}`, cache trong ngữ cảnh RBAC; đổi gói thì phát `PlanChanged`.
- **Job:** `billing_reconcile` (đối chiếu hằng ngày với store).

## media (hạ tầng)
- `MediaService.presign_upload(user, kind, mime, size)`: kiểm danh sách kiểu file cho phép; ảnh tối đa 10 MB; video tối đa 60 giây và 100 MB; trả về URL PUT sống 15 phút cùng `media_key`.
- `MediaService.finalize(media_key)`: kiểm magic bytes; với video thì đẩy job `media_transcode` (H.264 720p, ảnh thumbnail, HLS là tuỳ chọn), cập nhật `post_media.status`.
- Phục vụ file qua CDN với URL ký có hạn; file trong CLB không công khai.
