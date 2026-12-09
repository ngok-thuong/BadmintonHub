# Danh mục API (sinh tự động)

> **Không sửa tay.** File này được sinh từ mục `## 7. API` của `docs/spec/features/F*.md` bằng `python3 docs/backend/tools/gen_api_catalog.py`.
> Tổng **206 endpoint** (đã bỏ trùng), tất cả nằm dưới tiền tố `/api/v1`. Quy ước chung xem [API-CONVENTIONS.md](API-CONVENTIONS.md).

| Nhóm | Số endpoint |
|---|---|
| `/clubs` | 45 |
| `/me` | 33 |
| `/sessions` | 23 |
| `/auth` | 14 |
| `/funds` | 14 |
| `/matches` | 10 |
| `/venues` | 7 |
| `/expense-requests` | 6 |
| `/posts` | 6 |
| `/invites` | 6 |
| `/webhooks` | 5 |
| `/bookings` | 5 |
| `/media` | 3 |
| `/billing` | 3 |
| `/players` | 2 |
| `/reports` | 2 |
| `/journal-entries` | 2 |
| `/payment-intents` | 2 |
| `/bank-transactions` | 2 |
| `/reactions` | 2 |
| `/comments` | 2 |
| `/join-requests` | 1 |
| `/permissions` | 1 |
| `/audit-exports` | 1 |
| `/ratings` | 1 |
| `/users` | 1 |
| `/explore` | 1 |
| `/admin` | 1 |
| `/grace-periods` | 1 |
| `/charges` | 1 |
| `/feed` | 1 |
| `/ws` | 1 |
| `/search` | 1 |

## `/admin`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F07 | `POST` | `/admin/venues/import?dry_run=true` | `platform.venue.manage` | Nhập CSV | `IMPORT_INVALID` |

## `/audit-exports`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F04 | `GET` | `/audit-exports/{job_id}` | Người tạo job | Trạng thái và link tải (24 giờ) | `NOT_FOUND` |

## `/auth`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F01 | `POST` | `/auth/link/confirm` | Khách có `link_token` | Hoàn tất liên kết sau OTP SĐT (`/auth/otp/request {link_token}` gửi mã tới SĐT của tài khoản) | `LINK_TOKEN_EXPIRED`, `OTP_INVALID` |
| F01 | `POST` | `/auth/logout` | Người chơi | Thu hồi phiên hiện tại | — |
| F01 | `POST` | `/auth/logout-all` | Người chơi | Thu hồi mọi phiên | — |
| F01 | `GET` | `/auth/me` | Người chơi | Thông tin tài khoản của phiên hiện tại (`UserOut` có `has_password`; `AuthResponse.user` cùng dạng) | `TOKEN_EXPIRED`, `SESSION_REVOKED` |
| F01 | `POST` | `/auth/otp/request` | Khách (`purpose=link_email`: Người chơi) | **Email (UC-01-08, UC-01-11):** body `{email, purpose (login/link_email/reset_password), device?, captcha_token?}` (`reset_password` cần `password` trong `LOGIN_METHODS`; email không có tài khoản thì không gửi thư, phản hồi vẫn giống hệt), header `X-Firebase-AppCheck`, `X-Installation-Id`; trả `{challenge_id, masked_email, masked, channel:"email", expires_at, resend_after_s}`, luôn cùng dạng | `EMAIL_INVALID`, `EMAIL_DISPOSABLE`, `EMAIL_LOCKED`, `EMAIL_UNDELIVERABLE`, `OTP_RESEND_TOO_SOON`, `OTP_RATE_LIMITED`, `CAPTCHA_REQUIRED`, `CLIENT_ATTESTATION_FAILED`, `LOGIN_METHOD_DISABLED` |
| F01 | `POST` | `/auth/otp/resend` | Khách | Gửi lại mã mới trong cùng challenge (`sms`/`zalo`; email tự dùng kênh email) | `OTP_RESEND_TOO_SOON`, `OTP_RATE_LIMITED`, `CHANNEL_UNAVAILABLE`, `OTP_CHALLENGE_NOT_FOUND`, `EMAIL_LOCKED` |
| F01 | `POST` | `/auth/otp/verify` | Khách | Xác thực (SĐT hoặc email), tạo/đăng nhập user, trả token | `OTP_INVALID`, `OTP_EXPIRED`, `OTP_TOO_MANY_ATTEMPTS` (email: 429, SĐT: 400), `OTP_CHALLENGE_NOT_FOUND`, `EMAIL_LOCKED`, `ACCOUNT_SUSPENDED` |
| F01 | `GET` | `/auth/otp/{challenge_id}/status` | Khách có `challenge_id` | Trạng thái gửi email: trả `{challenge_id, channel, delivery_status}` với `queued`, `sent`, `delivery_failed` | `OTP_CHALLENGE_NOT_FOUND` |
| F01 | `POST` | `/auth/password/login` | Khách | **UC-01-10:** body `{email, password, device?}` → `AuthResponse` (`is_new_user=false`); không tạo tài khoản | `INVALID_CREDENTIALS`, `PASSWORD_LOCKED`, `RATE_LIMITED`, `ACCOUNT_SUSPENDED`, `LOGIN_METHOD_DISABLED` |
| F01 | `POST` | `/auth/password/reset` | Khách có `challenge_id` | **UC-01-11:** body `{challenge_id, code, password, device?}` → `AuthResponse`; thu hồi mọi phiên cũ | `WEAK_PASSWORD`, `OTP_INVALID`, `OTP_EXPIRED`, `OTP_TOO_MANY_ATTEMPTS`, `OTP_CHALLENGE_NOT_FOUND`, `EMAIL_LOCKED`, `ACCOUNT_SUSPENDED`, `LOGIN_METHOD_DISABLED` |
| F01 | `POST` | `/auth/refresh` | Có refresh token | Xoay vòng token | `REFRESH_TOKEN_INVALID`, `REFRESH_TOKEN_REUSED`, `SESSION_REVOKED`, `ACCOUNT_DELETED` |
| F01 | `POST` | `/auth/social` | Khách | Đăng nhập Google / Facebook; body `{provider, token, nonce?, full_name?, device?}` (Facebook iOS: token Limited Login + nonce bắt buộc) | `SOCIAL_TOKEN_INVALID`, `ACCOUNT_LINK_REQUIRED`, `ACCOUNT_SUSPENDED`, `LOGIN_METHOD_DISABLED` |
| F04 | `POST` | `/auth/step-up` | Đăng nhập | Body `{purpose, club_id, payload_hash}` → `{challenge_id, level, otp_channel, expires_at}` | `STEP_UP_LOCKED`, `RATE_LIMITED` |
| F04 | `POST` | `/auth/step-up/{challenge_id}/verify` | Chủ challenge | Body `{otp?, device_signature?}` → `{step_up_token, expires_at}` | `STEP_UP_INVALID`, `STEP_UP_EXPIRED`, `STEP_UP_LOCKED` |

## `/bank-transactions`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `POST` | `/bank-transactions/{id}/assign` | `fund.payment.confirm` + step-up | Gán người và khoản | `BANK_TXN_ALREADY_MATCHED`, `ALLOCATION_EXCEEDS_AMOUNT`, `STEP_UP_REQUIRED` |
| F08 | `POST` | `/bank-transactions/{id}/ignore` | `fund.payment.confirm` + step-up | Đánh dấu không thuộc quỹ | `BANK_TXN_ALREADY_MATCHED` |

## `/billing`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F12 | `POST` | `/billing/apple/verify` | đã đăng nhập (người mua) | Xác minh JWS transaction | `SIGNATURE_INVALID`, `PURCHASE_CLUB_MISMATCH`, `PURCHASE_TOKEN_IN_USE` |
| F12 | `POST` | `/billing/google/verify` | đã đăng nhập (người mua) | Xác minh `purchaseToken`, cấp Pro, acknowledge | `PURCHASE_INVALID`, `PURCHASE_CLUB_MISMATCH`, `PURCHASE_TOKEN_IN_USE`, `STORE_UNAVAILABLE` |
| F12 | `POST` | `/billing/restore` | `billing.subscribe` | Khôi phục danh sách giao dịch | `PURCHASE_TOKEN_IN_USE`, `RATE_LIMITED` |

## `/bookings`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F07 | `POST` | `/bookings` | `booking.create` (+ `booking.peak_hold` khi có `club_id` và đặt giờ cao điểm) | Giữ chỗ, có `Idempotency-Key` | `COURT_UNAVAILABLE`, `INVALID_SLOT`, `BOOKING_TOO_LONG`, `BOOKING_IN_PAST`, `HOLD_LIMIT_REACHED`, `VENUE_NOT_BOOKABLE`, `MEMBER_RESTRICTED` |
| F07 | `POST` | `/bookings/quote` | `booking.create` | Tạm tính giá cho `items` | `INVALID_SLOT`, `SLOT_OUTSIDE_OPEN_HOURS` |
| F07 | `DELETE` | `/bookings/{id}` | Người giữ hoặc BCM của CLB | Huỷ | `BOOKING_LINKED_TO_SESSION` (phải huỷ buổi trước) |
| F07 | `GET` | `/bookings/{id}` | Người giữ hoặc BCM của CLB | Xem một lần giữ (cả nhóm) | `BOOKING_NOT_FOUND` |
| F07 | `POST` | `/bookings/{id}/confirm` | Người giữ | `held → confirmed` | `BOOKING_EXPIRED` |

## `/charges`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `POST` | `/charges/{id}/waive` | `fund.charge.waive` + step-up | Miễn / giảm | `WAIVER_EXCEEDS_OUTSTANDING`, `WAIVER_SELF_FORBIDDEN`, `CHARGE_NOT_OPEN` |

## `/clubs`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F03 | `POST` | `/clubs` | Đăng nhập | Tạo CLB (`Idempotency-Key`) | `VALIDATION_ERROR`, `SCHEDULE_REQUIRED`, `CLUB_LIMIT_REACHED` |
| F03 | `GET` | `/clubs/search?q&near&elo&slot&mode&cursor` | Đăng nhập (P1) | Tìm CLB `listed` | `RATE_LIMITED` |
| F01 | `GET` | `/clubs/suggestions?context=onboarding` | Người chơi | Gợi ý CLB (F03) | — |
| F04 | `POST` | `/clubs/{club_id}/audit-exports` | `audit.export` + step-up L1 | Body `{format: pdf/xlsx, from, to, category?}` → `{job_id}` (P2) | `PLAN_FEATURE_REQUIRED`, `EXPORT_RANGE_TOO_LARGE` |
| F04 | `GET` | `/clubs/{club_id}/audit-logs` | `audit.view` | Lọc `category, actor_id, target_id, from, to, q, cursor`. Mỗi trang 20 | `PLAN_FEATURE_REQUIRED` |
| F04 | `GET` | `/clubs/{club_id}/audit-logs/summary?days=30` | `audit.view` | Chỉ số hero | — |
| F04 | `POST` | `/clubs/{club_id}/audit-logs/verify` | `audit.verify` | Body `{to_seq?}` → `{valid, checked, broken_at_seq?, checkpoint_date}` | `PLAN_FEATURE_REQUIRED` (khi vượt 30 ngày ở gói Miễn phí) |
| F04 | `GET` | `/clubs/{club_id}/audit-logs/{audit_id}` | `audit.view` | Chi tiết, kèm 1 bản liền trước và 1 bản liền sau trong chuỗi | `NOT_FOUND` |
| F12 | `GET` | `/clubs/{club_id}/billing` | `billing.view` | Gói, số thành viên và giới hạn, `trial_eligible`, subscription, người mua | `PERMISSION_DENIED` |
| F12 | `POST` | `/clubs/{club_id}/billing/cancel-renewal` | **người mua** | Android: gọi `purchases.subscriptions.cancel`. iOS: trả link Manage Subscriptions | `NOT_PURCHASER`, `STORE_UNAVAILABLE` |
| F12 | `POST` | `/clubs/{club_id}/billing/checkout` | `billing.subscribe` | Tạo `pending`, trả ID ẩn danh để gắn vào giao dịch | `SUBSCRIPTION_ALREADY_ACTIVE`, `PERMISSION_DENIED` |
| F09 | `GET` | `/clubs/{club_id}/feed?type=&cursor=&limit=` | `feed.view` | Bảng tin CLB, bài ghim trước | `FEED_FORBIDDEN`, `INVALID_CURSOR` |
| F08 | `GET` | `/clubs/{club_id}/finance-policy` | `fund.view` | Xem quy chế quỹ |  |
| F08 | `PUT` | `/clubs/{club_id}/finance-policy` | `fund.policy.update` + step-up | Sửa quy chế quỹ | `VALIDATION_ERROR` |
| F08 | `GET` | `/clubs/{club_id}/fund` | `fund.view` | Số dư, khả dụng, tạm giữ, thời điểm đối soát | `FUND_BANK_NOT_LINKED`, `PERMISSION_DENIED` |
| F08 | `PUT` | `/clubs/{club_id}/fund/bank-account` | `fund.account.update` + step-up | Liên kết TK ngân hàng của CLB, bật webhook (trả secret 1 lần). `rotate_webhook_secret: true` cấp secret mới cho cùng nhà cung cấp, secret cũ còn nhận 24 giờ (BR-08-14) | `BANK_NOT_SUPPORTED`, `BANK_ACCOUNT_IN_USE` |
| F04 | `GET` | `/clubs/{club_id}/members/{member_id}/access` | `roles.assign` | Vai trò, scope, ghi đè, `lock_reason`, `version`, phần nợ | `PERMISSION_DENIED` |
| F04 | `PUT` | `/clubs/{club_id}/members/{member_id}/access` | `roles.assign` / `roles.scope.update` / `roles.override` | Body `{role, scope, overrides[], reason}`. Header `If-Match`, `X-Step-Up-Token` | `MEMBER_HAS_DEBT`, `ROLE_REQUIRES_TRANSFER`, `SELF_PRIVILEGE_CHANGE`, `LIMIT_ABOVE_THRESHOLD`, `OVERRIDE_NOT_ALLOWED`, `VERSION_CONFLICT`, `STEP_UP_REQUIRED` |
| F08 | `POST` | `/clubs/{club_id}/members/{member_id}/grace-periods` | `fund.grace.grant` + step-up | Cấp ân hạn | `GRACE_ALREADY_ACTIVE`, `GRACE_NOT_ELIGIBLE`, `GRACE_COMMIT_REQUIRED`, `GUARANTOR_MUST_BE_CHAIRMAN` |
| F04 | `GET` | `/clubs/{club_id}/permissions/me` | Thành viên | Quyền hiệu lực và scope của tôi (để ẩn hoặc hiện nút) | `NOT_A_MEMBER` |
| F09 | `POST` | `/clubs/{club_id}/posts` | `feed.post` (`feed.announce` với thông báo) | Đăng bài | `POST_EMPTY`, `POST_BODY_TOO_LONG`, `MEDIA_TOO_MANY`, `MEDIA_MIXED_NOT_ALLOWED`, `POST_TYPE_FORBIDDEN`, `MATCH_TAG_FORBIDDEN`, `TAG_INVALID`, `CONTENT_BLOCKED`, `MEMBER_RESTRICTED_DEBT`, `RATE_LIMITED` |
| F09 | `GET` | `/clubs/{club_id}/reports?status=` | `feed.moderate` | Hàng chờ báo cáo |  |
| F03 | `GET` | `/clubs/{id}` | `club.view` | Tổng quan, `version` | `NOT_A_MEMBER` |
| F03 | `PATCH` | `/clubs/{id}` | `club.update` | Sửa thông tin, `join_mode`, `listed`, câu hỏi, Elo (`If-Match`) | `VERSION_CONFLICT`, `VALIDATION_ERROR` |
| F07 | `GET` | `/clubs/{id}/court-holds` | Thành viên | Danh sách lịch giữ | — |
| F07 | `POST` | `/clubs/{id}/court-holds` | `venue.hold.manage` | Tạo lịch giữ cố định | `COURT_UNAVAILABLE`, `HOLD_TOO_SHORT`, `VENUE_NOT_BOOKABLE` |
| F07 | `DELETE` | `/clubs/{id}/court-holds/{hid}?from=` | `venue.hold.manage` | Kết thúc lịch giữ từ một ngày | — |
| F03 | `POST` | `/clubs/{id}/invitations` | `members.invite` | Mời trực tiếp `{invitee_id, message}` | `ALREADY_MEMBER`, `INVITE_POLICY_BLOCKED`, `MEMBER_BANNED` |
| F10 | `GET` | `/clubs/{id}/invite` | `members.invite` | Mã CLB đang hoạt động | `PERMISSION_DENIED` |
| F10 | `POST` | `/clubs/{id}/invites` | `members.invite` | Tạo mã CLB `{expires_in, max_uses, requires_approval}` | `PLAN_FEATURE_REQUIRED` |
| F03 | `POST` | `/clubs/{id}/join-requests` | Đăng nhập | Gửi yêu cầu (từ khám phá) `{message, answers}` | `JOIN_REQUEST_EXISTS`, `JOIN_REQUEST_COOLDOWN`, `ALREADY_MEMBER`, `MEMBER_BANNED`, `CLUB_INVITE_ONLY` |
| F03 | `POST` | `/clubs/{id}/join-requests/{rid}:approve` | `members.approve` | Duyệt | `JOIN_REQUEST_NOT_PENDING`, `JOIN_REQUEST_EXPIRED`, `PLAN_MEMBER_LIMIT` |
| F03 | `POST` | `/clubs/{id}/join-requests/{rid}:reject` | `members.approve` | `{reason?, share_reason}` | `JOIN_REQUEST_NOT_PENDING` |
| F03 | `GET` | `/clubs/{id}/join-requests?status=pending` | `members.approve` | Hàng chờ | `PERMISSION_DENIED` |
| F06 | `GET` | `/clubs/{id}/leaderboard?period=&cursor=` | Thành viên | BXH | — |
| F03 | `DELETE` | `/clubs/{id}/members/me` | Thành viên | Rời CLB | `CHAIRMAN_MUST_TRANSFER` |
| F03 | `GET` | `/clubs/{id}/members/stats` | `members.view` | Đếm theo vai trò, chờ duyệt, giới hạn gói | — |
| F03 | `POST` | `/clubs/{id}/members/{mid}:remove` | `members.remove` + step-up L1 | `{reason, ban}` | `CANNOT_REMOVE_CHAIRMAN`, `STEP_UP_REQUIRED` |
| F06 | `POST` | `/clubs/{id}/members/{uid}/rating-adjustments` | `elo.adjust` | Chỉnh Elo tay | `SELF_ADJUST_FORBIDDEN`, `RATING_ADJUST_LIMIT`, `NOTE_REQUIRED`, `STEP_UP_REQUIRED` |
| F03 | `GET` | `/clubs/{id}/members?filter=all\|admins\|debt\|pending&q&cursor` | `members.view` (`debt` cần `members.view_debt`) | Danh bạ | `PERMISSION_DENIED` |
| F03 | `POST` | `/clubs/{id}/ownership-transfers` | `club.transfer` + step-up L2 | `{to_member_id, my_next_role}` (P1) | `TRANSFER_TARGET_INELIGIBLE`, `TRANSFER_PENDING_EXISTS` |
| F03 | `GET` | `/clubs/{id}/public` | Công khai | Trang công khai (CLB `listed`) | `CLUB_INVITE_ONLY`, `CLUB_NOT_FOUND` |
| F03 | `PUT` | `/clubs/{id}/schedules` | `club.update` | Thay toàn bộ lịch cố định | `SCHEDULE_REQUIRED` |
| F05 | `POST` | `/clubs/{id}/sessions` | `session.create` | Tạo buổi, hoặc tạo chuỗi nếu có `rrule` | `FUND_INSUFFICIENT`, `COURT_UNAVAILABLE`, `INVALID_TIME_RANGE`, `RRULE_INVALID` |
| F05 | `GET` | `/clubs/{id}/sessions?from&to` | `session.view` | Lịch của một CLB | `PERMISSION_DENIED` |

## `/comments`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F09 | `POST` | `/comments/{id}/hide` | `feed.moderate` | Ẩn bình luận vi phạm | `REASON_REQUIRED` |
| F09 | `GET` | `/comments/{id}/replies?cursor=` | `feed.view` | Các trả lời còn lại |  |

## `/expense-requests`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `GET` | `/expense-requests/{id}` | `fund.view` | Chi tiết phiếu, tiến độ duyệt, khả dụng sau chi | `EXPENSE_NOT_FOUND` |
| F08 | `PATCH` | `/expense-requests/{id}` | người tạo, khi `draft` | Sửa nháp | `EXPENSE_NOT_DRAFT` |
| F08 | `POST` | `/expense-requests/{id}/approve` | `fund.expense.approve` + step-up | Duyệt một bước | `EXPENSE_SELF_APPROVAL_FORBIDDEN`, `EXPENSE_APPROVER_LIMIT_EXCEEDED`, `EXPENSE_CHAIRMAN_REQUIRED`, `EXPENSE_DUPLICATE_APPROVER`, `EXPENSE_ALREADY_DECIDED` |
| F08 | `POST` | `/expense-requests/{id}/copy` | người tạo | Sao chép phiếu bị từ chối thành nháp mới | `EXPENSE_NOT_REJECTED` |
| F08 | `POST` | `/expense-requests/{id}/mark-paid` | `fund.expense.pay` + step-up | Ghi đã chi kèm biên lai | `FUND_INSUFFICIENT_AVAILABLE`, `EXPENSE_RECEIPT_REQUIRED`, `EXPENSE_PAID_AMOUNT_MISMATCH` |
| F08 | `POST` | `/expense-requests/{id}/reject` | `fund.expense.approve` | Từ chối có lý do | `REJECT_REASON_REQUIRED`, `EXPENSE_NOT_PENDING` |

## `/explore`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F07 | `GET` | `/explore/open-sessions?lat&lng&radius_m&when&fits_my_elo&cursor` | Đăng nhập | Kèo mở | `LOCATION_REQUIRED` |

## `/feed`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F09 | `GET` | `/feed/public?club_id=&cursor=` | đã đăng nhập | Các bài `public` |  |

## `/funds`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `GET` | `/funds/{id}/bank-transactions?match_status=` | `fund.payment.confirm` | Hàng chờ đối soát |  |
| F08 | `POST` | `/funds/{id}/charges` | `fund.payment.confirm` | Tạo khoản phải thu thủ công | `CHARGE_ALREADY_EXISTS` |
| F08 | `GET` | `/funds/{id}/charges?user_id=&open_only=` | `fund.view` (của mình) / `members.view_debt` | Khoản phải thu | `PERMISSION_DENIED` |
| F08 | `POST` | `/funds/{id}/expense-requests` | `fund.expense.create` | Tạo hoặc gửi phiếu chi | `EXPENSE_AMOUNT_INVALID`, `EXPENSE_APPROVERS_UNAVAILABLE`, `MEMBER_RESTRICTED_DEBT` |
| F08 | `GET` | `/funds/{id}/expense-requests?status=` | `fund.view` | Danh sách phiếu (công khai) |  |
| F08 | `GET` | `/funds/{id}/holds` | `fund.view` | Các khoản tạm giữ đang hoạt động |  |
| F08 | `GET` | `/funds/{id}/ledger?type=&cursor=` | `fund.view` | Sổ giao dịch, phân trang theo cursor | `INVALID_CURSOR` |
| F08 | `POST` | `/funds/{id}/manual-receipts` | `fund.payment.confirm` + step-up | Ghi khoản thu không qua webhook | `PROOF_REQUIRED`, `SELF_CONFIRM_FORBIDDEN` |
| F08 | `POST` | `/funds/{id}/opening-balance` | `fund.account.update` + step-up | Ghi số dư đầu kỳ (T13), 1 lần | `OPENING_BALANCE_ALREADY_SET`, `FUND_BANK_NOT_LINKED` |
| F08 | `POST` | `/funds/{id}/payment-intents` | `fund.topup` | Tạo lệnh nạp VietQR | `PAYMENT_AMOUNT_INVALID`, `CHARGE_NOT_OPEN`, `PAYMENT_INTENT_LIMIT` |
| F08 | `POST` | `/funds/{id}/refunds` | `fund.refund` + step-up | Ghi hoàn tiền | `REFUND_EXCEEDS_CREDIT`, `REFUND_RECEIPT_REQUIRED` |
| F08 | `POST` | `/funds/{id}/reminders` | `fund.charge.remind` | Nhắc nợ | `REMINDER_RATE_LIMITED` |
| F08 | `GET` | `/funds/{id}/summary?months=6` | `fund.view` | Thu chi theo tháng, cơ cấu chi |  |
| F08 | `GET` | `/funds/{id}/topup-suggestions` | `fund.topup` | Khoản mở của mình, tổng nợ, số tiền gợi ý |  |

## `/grace-periods`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `POST` | `/grace-periods/{id}/cancel` | `fund.grace.grant` | Huỷ ân hạn | `GRACE_NOT_ACTIVE` |

## `/invites`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F10 | `GET` | `/invites/{code}` | **Công khai** (rate-limit) | Xem trước tối thiểu, `target_type`, trạng thái của tôi (nếu đã đăng nhập: đã đăng ký, đã là thành viên…) | `INVITE_NOT_FOUND`, `INVITE_EXPIRED`, `RATE_LIMITED` |
| F10 | `POST` | `/invites/{code}/accept` | Đăng nhập | Buổi: `{occurrence_date?, message?}`. CLB: `{message?, answers?}`. Header `Idempotency-Key` | `INVITE_EXPIRED`, `INVITE_MAX_USES`, `SESSION_MEMBERS_ONLY`, `MEMBER_HAS_DEBT`, `ELO_OUT_OF_RANGE`, `SESSION_FULL`, `WAITLIST_FULL`, `MEMBER_BANNED`, `ALREADY_MEMBER`, `JOIN_REQUEST_EXISTS`, `JOIN_REQUEST_COOLDOWN`, `PLAN_MEMBER_LIMIT`, `RATE_LIMITED` |
| F10 | `DELETE` | `/invites/{invite_id}` | như trên | Huỷ mã | — |
| F10 | `PATCH` | `/invites/{invite_id}` | Người tạo hoặc quyền tương ứng | Đổi cài đặt; với mã buổi thì cập nhật cả `sessions` (BR-10-09) | `VALIDATION_ERROR`, `PERMISSION_DENIED` |
| F10 | `GET` | `/invites/{invite_id}/stats` | Người tạo hoặc quyền tương ứng (P1) | Phễu và biểu đồ | `PERMISSION_DENIED` |
| F10 | `POST` | `/invites/{invite_id}:regenerate` | như trên | Huỷ mã cũ và tạo mã mới | `INVITE_EXPIRED` |

## `/join-requests`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F03 | `POST` | `/join-requests/{rid}:withdraw` | Người gửi | Rút yêu cầu | `JOIN_REQUEST_NOT_PENDING` |

## `/journal-entries`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `GET` | `/journal-entries/{id}` | `fund.view` | Chi tiết bút toán, postings, biên lai | `NOT_FOUND` |
| F08 | `POST` | `/journal-entries/{id}/reverse` | `fund.entry.reverse` + step-up | Đảo bút toán | `ENTRY_ALREADY_REVERSED`, `ENTRY_NOT_REVERSIBLE` |

## `/matches`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F06 | `GET` | `/matches/{id}` | Thành viên | Snapshot trạng thái, `last_seq`, xác nhận | — |
| F06 | `GET` | `/matches/{id}/confirm-qr` | Người ghi điểm | Token QR xác nhận (5 phút) | — |
| F06 | `POST` | `/matches/{id}/confirmations` | `match.confirm` (người trong đội) | Xác nhận hoặc khiếu nại | `NOT_PARTICIPANT`, `ALREADY_CONFIRMED`, `CONFIRM_QR_INVALID`, `MATCH_NOT_FINISHED`, `DISPUTE_WINDOW_CLOSED` |
| F06 | `POST` | `/matches/{id}/events` | Người ghi điểm | Gửi 1..200 sự kiện (`point`, `undo`, `serve_change`, `pause`, `resume`) | `NOT_SCORER`, `SCORER_CONFLICT`, `SEQ_GAP`, `SEQ_CONFLICT`, `SCORE_STATE_MISMATCH`, `MATCH_FINISHED`, `NOTHING_TO_UNDO`, `MATCH_PAUSED`, `MATCH_NOT_STARTED` |
| F06 | `GET` | `/matches/{id}/events?after_seq=` | Thành viên | Lấy bù sự kiện | — |
| F06 | `POST` | `/matches/{id}/resolve` | `match.score` | Xử lý khiếu nại | `INVALID_GAME_SCORE`, `SELF_RESOLVE_FORBIDDEN` |
| F06 | `POST` | `/matches/{id}/scorer` | Người ghi điểm hoặc BCM | Chuyển khoá ghi điểm | — |
| F06 | `POST` | `/matches/{id}/share-link` | Thành viên trong trận | Tạo hoặc thu hồi link livescore | — |
| F06 | `POST` | `/matches/{id}/start` | Người ghi điểm | `scheduled → live`, nhận khoá ghi điểm | `COURT_BUSY` |
| F06 | `POST` | `/matches/{id}/void` | `match.void` | Huỷ trận (đảo Elo nếu đã tính) | `STEP_UP_REQUIRED`, `VOID_WINDOW_CLOSED` |

## `/me`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F02 | `DELETE` | `/me` | Người chơi + step-up | Xoá tài khoản (202) | `ROLE_TRANSFER_REQUIRED`, `CONFIRMATION_MISMATCH`, `STEP_UP_REQUIRED`, `DELETION_IN_PROGRESS`, `ACTIVE_MATCH_IN_PROGRESS` |
| F02 | `GET` | `/me` | Người chơi | Hồ sơ + rating mùa hiện tại + hạng + tiến độ | — |
| F01 | `GET` | `/me/auth-sessions` | Người chơi | Danh sách thiết bị đang đăng nhập (P1) | — |
| F01 | `DELETE` | `/me/auth-sessions/{id}` | Người chơi | Đăng xuất một thiết bị (P1) | `NOT_FOUND` |
| F02 | `POST` | `/me/avatar:upload-url` | Người chơi | URL ký sẵn upload ảnh | `MEDIA_TYPE_UNSUPPORTED` |
| F02 | `GET` | `/me/blocks?cursor=` | Người chơi | Danh sách chặn | — |
| F07 | `GET` | `/me/bookings?status=` | Đăng nhập | Booking của tôi | — |
| F03 | `GET` | `/me/club-requests` | Đăng nhập | Yêu cầu đã gửi (`pending`) và lời mời nhận được (`pending`) | — |
| F03 | `GET` | `/me/clubs?group=managed\|joined` | Đăng nhập | CLB của tôi, kèm vai trò, chỉ số, việc cần làm | — |
| F02 | `POST` | `/me/data-export` | Người chơi | Xuất dữ liệu cá nhân JSON (P1, ≤ 72 giờ) | `EXPORT_RATE_LIMITED` |
| F02 | `GET` | `/me/deletion-check` | Người chơi | Điều kiện chặn, cảnh báo | — |
| F01 | `PUT` | `/me/devices/{installation_id}` | Người chơi | Upsert `platform`, `push_token`, `app_version` | `VALIDATION_ERROR` |
| F02 | `POST` | `/me/email:verify` | Người chơi | Gửi link xác minh email | `EMAIL_RATE_LIMITED` |
| F01 | `GET` | `/me/identities` | Người chơi | Danh sách danh tính | — |
| F01 | `POST` | `/me/identities` | Người chơi | Liên kết danh tính (P1): `{provider:"google"/"facebook", token, nonce?}` hoặc `{provider:"phone"/"email", challenge_id, code}` (OTP `purpose` `link_phone` / `link_email`) | `IDENTITY_IN_USE`, `SOCIAL_TOKEN_INVALID`, `OTP_INVALID` |
| F01 | `DELETE` | `/me/identities/{id}` | Người chơi + step-up | Gỡ danh tính (P1) | `LAST_IDENTITY`, `STEP_UP_REQUIRED`, `PHONE_REQUIRED_FOR_ROLE` |
| F11 | `GET` | `/me/notifications/quiet-hours` | Người chơi | `{enabled, start, end}` (mặc định `true`, `22:00`, `06:00`, theo múi giờ thiết bị) | — |
| F11 | `PUT` | `/me/notifications/quiet-hours` | Người chơi | Đặt giờ yên lặng (các field gửi lên được trộn vào cài đặt hiện tại); cũng đọc/ghi được qua `PATCH /me/settings` → `notify.quiet_hours` | `VALIDATION_ERROR` |
| F11 | `GET` | `/me/notifications/unread-count` | Người chơi | `{total, session_match, fund, club}` | — |
| F11 | `DELETE` | `/me/notifications/{id}` | Người chơi | Xoá cứng | `NOTIFICATION_NOT_FOUND` |
| F11 | `POST` | `/me/notifications/{id}/actions/{action}` | Người chơi + quyền nghiệp vụ | Thực hiện hành động | `ACTION_ALREADY_HANDLED`, `ACTION_EXPIRED`, `ACTION_NOT_ALLOWED`, `PERMISSION_DENIED`, lỗi module nguồn |
| F11 | `POST` | `/me/notifications/{id}:read` | Người chơi | Đánh dấu đã đọc (idempotent) | `NOTIFICATION_NOT_FOUND` |
| F11 | `POST` | `/me/notifications:read-all` | Người chơi | `{filter, before}` đánh dấu đã đọc hàng loạt | — |
| F11 | `GET` | `/me/notifications?filter=all\|session_match\|fund\|club&club_id=&cursor=&limit=20` | Người chơi | Danh sách, mới nhất trước, cursor `(created_at, id)` | `VALIDATION_ERROR` |
| F01 | `PUT` | `/me/onboarding/profile` | Người chơi mới | Lưu bước 2, tạo `player_ratings` | `VALIDATION_ERROR`, `ALREADY_ONBOARDED` |
| F01 | `POST` | `/me/onboarding:complete` | Người chơi | Ghi lựa chọn bước 3 (phễu) | — |
| F01 | `POST` | `/me/password` | Người chơi (kể cả chưa onboarded) | **BR-01-47:** body `{password, current_password?, step_up_token?}` → `204`; đặt lần đầu (phiên ≤ 15 phút hoặc step-up `password.change`) hoặc đổi (mật khẩu hiện tại hoặc step-up); đổi thì thu hồi các phiên khác | `WEAK_PASSWORD`, `INVALID_PASSWORD`, `STEP_UP_REQUIRED`, `PASSWORD_LOCKED`, `EMAIL_REQUIRED` |
| F03 | `PUT` | `/me/primary-club` | Thành viên CLB đó | `{club_id}` | `NOT_A_MEMBER` |
| F02 | `PATCH` | `/me/profile` | Người chơi | Sửa hồ sơ (`If-Match`) | `VALIDATION_ERROR`, `DISPLAY_NAME_NOT_ALLOWED`, `PRECONDITION_FAILED`, `SELF_RATING_LOCKED` |
| F05 | `GET` | `/me/sessions?from&to&filter` | Đăng nhập | Lịch của tôi, gồm CLB và kèo mở | `RANGE_TOO_LARGE` |
| F02 | `GET` | `/me/stats?period=month\|season\|year` | Người chơi | Thống kê BR-02-07 | `VALIDATION_ERROR` |
| F11 | `GET` | `/me/stream` | Người chơi | SSE fallback, cùng sự kiện với kênh `user:{id}` | `UNAUTHORIZED` |
| F07 | `GET` | `/me/venue-bookmarks` | Đăng nhập | Sân đã lưu | — |

## `/media`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F09 | `POST` | `/media/uploads` | `feed.post` | Cấp presigned URL (PUT hoặc multipart) | `MEDIA_TOO_LARGE`, `MEDIA_UNSUPPORTED_TYPE`, `MEDIA_DURATION_EXCEEDED` |
| F09 | `POST` | `/media/uploads/{id}/complete` | người upload | Xác minh object, đưa vào hàng đợi transcode | `MEDIA_UPLOAD_EXPIRED`, `MEDIA_SIZE_MISMATCH` |
| F09 | `GET` | `/media/{id}` | người upload | Trạng thái xử lý media | `NOT_FOUND` |

## `/payment-intents`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F08 | `POST` | `/payment-intents/{id}/cancel` | chủ intent | Huỷ lệnh | `PAYMENT_INTENT_NOT_PENDING` |
| F08 | `POST` | `/payment-intents/{id}/proof` | chủ intent | Gửi ảnh bằng chứng chuyển khoản | `MEDIA_NOT_READY` |

## `/permissions`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F04 | `GET` | `/permissions` | Đăng nhập | Danh mục key, nhóm, mức step-up, cờ ghi đè được | — |

## `/players`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F02 | `GET` | `/players/{id}` | Người chơi | Hồ sơ công khai đã lọc quyền riêng tư | `PLAYER_NOT_FOUND` |
| F02 | `GET` | `/players/{id}/head-to-head` | Người chơi | Đối đầu với tôi + xác suất thắng | `PLAYER_NOT_FOUND` |

## `/posts`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F09 | `DELETE` | `/posts/{id}` | tác giả, `feed.moderate` | Xoá mềm | `POST_NOT_FOUND` |
| F09 | `GET` | `/posts/{id}` | `feed.view` hoặc bài `public` | Chi tiết bài | `POST_NOT_FOUND` |
| F09 | `PATCH` | `/posts/{id}` | tác giả | Sửa nội dung và các trường gắn kèm | `PERMISSION_DENIED`, `CONTENT_BLOCKED` |
| F09 | `POST` | `/posts/{id}/comments` | `feed.comment` | Bình luận hoặc trả lời | `COMMENTS_DISABLED`, `COMMENT_BODY_INVALID`, `COMMENT_PARENT_INVALID`, `CONTENT_BLOCKED` |
| F09 | `GET` | `/posts/{id}/comments?sort=&cursor=` | `feed.view` | Bình luận gốc, kèm 2 trả lời đầu |  |
| F09 | `GET` | `/posts/{id}/reactions?kind=` | `feed.view` | Danh sách người thả cảm xúc |  |

## `/ratings`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F06 | `POST` | `/ratings/preview` | Thành viên | `{team_a:[ids], team_b:[ids]}` → `E_A`, Δ khi thắng và khi thua | — |

## `/reactions`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F09 | `PUT` | `/reactions` | `feed.react` | Thả hoặc đổi cảm xúc | `REACTION_KIND_INVALID`, `POST_NOT_FOUND` |
| F09 | `DELETE` | `/reactions?target_type=&target_id=` | `feed.react` | Gỡ cảm xúc |  |

## `/reports`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F02 | `POST` | `/reports` | Người chơi | Báo cáo người chơi / nội dung | `CANNOT_TARGET_SELF`, `REPORT_DUPLICATE` |
| F09 | `POST` | `/reports/{id}/resolve` | `feed.moderate` | Xử lý báo cáo: `dismiss` hoặc `hide` | `REPORT_ALREADY_RESOLVED` |

## `/search`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F11 | `GET` | `/search?q=&type=all\|venue\|session\|player\|club&lat=&lng=&cursor=&limit=` | Người chơi | Tìm kiếm chung | `VALIDATION_ERROR`, `SEARCH_RATE_LIMITED`, `INVITE_LOOKUP_RATE_LIMITED` |

## `/sessions`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F05 | `GET` | `/sessions/{id}` | Thành viên / có mã | Chi tiết, số đếm, chi phí, trạng thái của tôi | `SESSION_NOT_FOUND`, `SESSION_MEMBERS_ONLY` |
| F06 | `GET` | `/sessions/{id}/bench` | `match.create` | Người đã check-in và đang rảnh, kèm `waited_turns` | — |
| F05 | `POST` | `/sessions/{id}/cancel` | `session.cancel` | Huỷ buổi, giải phóng hold | `SESSION_LOCKED` |
| F05 | `POST` | `/sessions/{id}/check-in` | Chủ đăng ký | Check-in `geo` hoặc `qr` | `CHECKIN_TOO_EARLY`, `CHECKIN_CLOSED`, `CHECKIN_OUT_OF_RANGE`, `CHECKIN_QR_INVALID` |
| F05 | `GET` | `/sessions/{id}/check-in-qr` | `session.checkin.manage` | Token QR xoay 30 giây | — |
| F05 | `PUT` | `/sessions/{id}/expenses` | `session.cost.edit` | Thay danh sách chi phí và quỹ bù | `INVALID_AMOUNT`, `FUND_INSUFFICIENT`, `VERSION_CONFLICT` |
| F05 | `POST` | `/sessions/{id}/finish` | `session.update` | Kết thúc buổi sớm | `SESSION_NOT_ONGOING` |
| F10 | `GET` | `/sessions/{id}/invite?date=` | `session.invite` | Mã đang hoạt động của buổi (tự tạo nếu chưa có), kèm thống kê tóm tắt | `PERMISSION_DENIED`, `INVITE_EXPIRED` |
| F10 | `POST` | `/sessions/{id}/invites` | `session.invite` | Tạo mã cho buổi hoặc cho một ngày của buổi lặp lại | `PLAN_FEATURE_REQUIRED`, `VALIDATION_ERROR` |
| F06 | `GET` | `/sessions/{id}/matches` | Thành viên | Danh sách trận của buổi (đang đấu, chờ sân, đã xong) | — |
| F06 | `POST` | `/sessions/{id}/matches` | `match.create` | Tạo trận | `PLAYER_NOT_CHECKED_IN`, `PLAYER_BUSY`, `EVENT_TYPE_MISMATCH`, `COURT_BUSY`, `PLAYER_NOT_RANKED_ELIGIBLE` |
| F06 | `POST` | `/sessions/{id}/matches/results` | `match.score` | Nhập kết quả đã đấu | `INVALID_GAME_SCORE`, `INVALID_MATCH_SCORE` |
| F06 | `POST` | `/sessions/{id}/pairing/suggest` | `match.create` | Gợi ý đội hình cân bằng (§3.1) | `NOT_ENOUGH_PLAYERS` |
| F05 | `POST` | `/sessions/{id}/publish` | `session.update` | `draft → open`, tạo hold | `FUND_INSUFFICIENT` |
| F05 | `POST` | `/sessions/{id}/registrations` | `session.register` (BCM: `session.roster.manage`) | Đăng ký, vào hàng chờ, hoặc BCM thêm tay | `SESSION_FULL`, `WAITLIST_FULL`, `REGISTRATION_CLOSED`, `ELO_OUT_OF_RANGE`, `MEMBER_RESTRICTED`, `ALREADY_REGISTERED`, `SESSION_NOT_OPEN` |
| F05 | `DELETE` | `/sessions/{id}/registrations/me` | Chủ đăng ký | Huỷ hoặc rời hàng chờ | `CANCEL_TOO_LATE`, `NOT_REGISTERED` |
| F05 | `DELETE` | `/sessions/{id}/registrations/{rid}` | `session.roster.manage` | Bớt người | — |
| F05 | `PATCH` | `/sessions/{id}/registrations/{rid}` | `session.checkin.manage` | Đổi `no_show`/`checked_in`, miễn phí huỷ | `SESSION_ALREADY_SETTLED` |
| F05 | `POST` | `/sessions/{id}/registrations/{rid}/check-in` | `session.checkin.manage` | Điểm danh hộ | — |
| F05 | `GET` | `/sessions/{id}/registrations?status=` | Thành viên | Danh sách đăng ký và hàng chờ | — |
| F05 | `POST` | `/sessions/{id}/settle` | `session.settle` | Tất toán | `SESSION_NOT_FINISHED`, `SESSION_ALREADY_SETTLED`, `SELF_APPROVAL_FORBIDDEN`, `STEP_UP_REQUIRED` |
| F05 | `GET` | `/sessions/{id}/settlement/preview` | Thành viên | Xem phí/người, dư, danh sách tính phí | — |
| F05 | `PATCH` | `/sessions/{id}?scope=this\|this_and_following` | `session.update` | Sửa buổi | `SESSION_LOCKED`, `CAPACITY_BELOW_REGISTERED`, `VERSION_CONFLICT` |

## `/users`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F06 | `GET` | `/users/{id}/rating-events?cursor=` | Theo `elo_visibility` | Lịch sử Elo (F02) | — |

## `/venues`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F07 | `GET` | `/venues/{id}` | Công khai | Chi tiết, bảng giá hôm nay, lịch giữ của CLB | `VENUE_NOT_FOUND` |
| F07 | `GET` | `/venues/{id}/availability?date&days=1..7` | `venue.view` | Lưới ô 30 phút cho từng court | `VENUE_NOT_BOOKABLE` |
| F07 | `GET` | `/venues/{id}/open-sessions` | Đăng nhập | Kèo mở tại một sân | — |
| F07 | `DELETE` | `/venues/{id}/reviews/me` | Tác giả | Xoá đánh giá | — |
| F07 | `PUT` | `/venues/{id}/reviews/me` | `venue.review.create` | Tạo hoặc sửa đánh giá | `REVIEW_NOT_ELIGIBLE`, `INVALID_STARS` |
| F07 | `GET` | `/venues/{id}/reviews?cursor` | Công khai | Danh sách đánh giá, phân bố sao | — |
| F07 | `GET` | `/venues?lat&lng&radius_m&q&amenities&max_price&min_rating&available=tonight&cursor` | Công khai | Tìm sân | `RADIUS_TOO_LARGE`, `LOCATION_REQUIRED` |

## `/webhooks`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F12 | `POST` | `/webhooks/app-store/asn` | **JWS x5c** (Apple Root CA G3) | Nhận ASN v2 | `401 WEBHOOK_SIGNATURE_INVALID` |
| F08 | `POST` | `/webhooks/bank/{provider}` | **Chữ ký HMAC** + IP allowlist | Nhận biến động. Luôn trả 200 nếu chữ ký đúng | `WEBHOOK_SIGNATURE_INVALID`, `WEBHOOK_TIMESTAMP_SKEW` |
| F01 | `POST` | `/webhooks/email/{provider}` | Chữ ký Svix (Resend) / `?token=` (Brevo) | `provider` = `resend` hoặc `brevo`. Bounce cứng, complaint → chặn gửi 30 ngày; trả `{ok, suppressed}` | `WEBHOOK_SIGNATURE_INVALID` |
| F12 | `POST` | `/webhooks/google-play/rtdn` | **OIDC JWT** của Pub/Sub (`aud`, `email`) | Nhận RTDN | `401 WEBHOOK_SIGNATURE_INVALID` |
| F09 | `POST` | `/webhooks/media/{provider}` | **Chữ ký HMAC** (nếu dùng dịch vụ transcode hoặc kiểm duyệt managed) | Nhận kết quả transcode và kiểm duyệt | `WEBHOOK_SIGNATURE_INVALID` |

## `/ws`

| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|---|
| F11 | `WS` | `/ws` | Người chơi | WebSocket (kênh chính), kênh `user:{id}`: `notification.created`, `notification.updated`, `unread_count` | `UNAUTHORIZED` |
