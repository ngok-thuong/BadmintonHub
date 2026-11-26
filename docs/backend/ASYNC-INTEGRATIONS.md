# Bất đồng bộ & tích hợp ngoài

## 1. Job nền (ARQ trên Redis)
Tiến trình `worker` chạy các job từ hàng đợi. Tiến trình `scheduler` chạy theo lịch cron (ARQ `cron_jobs`). Mọi job **idempotent**: chạy lại không gây sai dữ liệu. Job ghi dữ liệu dùng advisory lock theo đối tượng để không chạy chồng nhau.

| Job | Lịch / kích hoạt | Việc làm | Module |
|---|---|---|---|
| `outbox_relay` | liên tục (1 giây) | Đọc `outbox_events` chưa publish → đẩy sang handler (thông báo, Elo, realtime) → đánh dấu `published_at`. Thử lại có backoff, tối đa 10 lần | platform |
| `session_materialize_series` | 00:05 hằng ngày | Sinh `sessions` cho 14 ngày tới từ `session_series` (bỏ `exdates`) | M6 |
| `session_close_registration` | mỗi phút | `registration_closes_at` đã qua thì `status='closed'` | M6 |
| `session_reminders` | mỗi phút (giây 25) | Gửi nhắc trước giờ đấu theo `remind_before_min` của từng người (mặc định 2 giờ; rơi vào giờ yên lặng thì 21:00 tối hôm trước, F11 BR-11-07). Đánh dấu `session_registrations.reminded_start_at` rồi phát `session.reminder_due`; relay kiểm tra lại buổi (huỷ, đổi giờ) trước khi tạo `session_reminder` | M6/M12 |
| `waitlist_promote` | sự kiện `RegistrationCancelled` | Đôn người đầu hàng chờ, cho 30 phút để xác nhận | M6 |
| `session_mark_no_show` | `end_at` + 30 phút | Người đã đăng ký mà chưa check-in thì `no_show` | M6 |
| `session_auto_settle` | `end_at` + 2 giờ | Nếu `expenses_confirmed_at` đã có thì tất toán; nếu chưa thì nhắc Thủ quỹ | M6/M9 |
| `match_auto_confirm` | mỗi 10 phút | Qua `confirm_deadline_at` mà không có khiếu nại thì `confirmed` | M7 |
| `elo_apply` | sự kiện `MatchConfirmed` / `MatchVoided` | Ghi `rating_events`, cập nhật `player_ratings` | M3 |
| `leaderboard_snapshot` | mỗi giờ | Chụp hạng để tính mũi tên lên/xuống | M3 |
| `badge_award` | sự kiện | Đánh giá điều kiện huy hiệu | M3 |
| `season_rollover` | 00:00 ngày 01/01 | Mở mùa mới, khởi tạo rating (giữ nguyên hoặc kéo về trung bình, tuỳ quyết định) | M3 |
| `dues_generate` | 00:10 ngày 01 hằng tháng | Sinh `charges` quỹ tháng cho mọi thành viên đang hoạt động (I-17) | M9 |
| `debt_evaluate_standing` | 06:00 hằng ngày và sau mỗi lần thanh toán | Tính lại `standing` → phát `StandingChanged` | M9 |
| `grace_expire` | mỗi 10 phút | Ân hạn hết hạn thì chuyển nợ hoặc nhắc người bảo lãnh (D-05) | M9 |
| `payment_intent_expire` | mỗi phút | Intent `pending` quá 15 phút thì `expired` | M9 |
| `bank_reconcile_retry` | mỗi 5 phút | Ghép lại các `bank_transactions` `unmatched` với intent vừa tạo | M9 |
| `expense_pending_ttl` | 07:00 hằng ngày | Phiếu chờ duyệt quá 14 ngày thì nhắc, sau đó tự huỷ | M9 |
| `invite_expire` | mỗi 5 phút | Mã qua `expires_at` hết hiệu lực | M11 |
| `join_request_expire` | 03:00 hằng ngày | Yêu cầu tham gia quá 14 ngày thì `expired` | M4 |
| `booking_hold_expire` | mỗi phút | Booking `held` quá 10 phút thì `expired` | M8 |
| `notification_dispatch` | hàng đợi | Gửi push (§3), áp giờ yên lặng | M12 |
| `notification_purge` | 04:00 hằng ngày | Xoá thông báo cũ hơn 90 ngày | M12 |
| `media_transcode` | hàng đợi (media-worker) | ffmpeg: H.264 720p và thumbnail; cập nhật `post_media.status` | media |
| `account_purge` | mỗi giờ | `deletion_requested_at` đã quá 72 giờ thì ẩn danh hoá | M2 |
| `otp_cleanup`, `auth_session_purge`, `idempotency_purge`, `outbox_purge` | hằng ngày | Dọn dữ liệu tạm (DATABASE §8) | platform |
| `send_email_otp` | theo yêu cầu (enqueue sau commit `otp/request`, `otp/resend`, step-up) | Gửi mã OTP email qua Resend, dự phòng Brevo, thử lại 1 s / 5 s / 20 s, cập nhật `delivery_status`; mã nằm trong payload ở dạng Fernet, `keep_result=0` (F01 UC-01-08, `EMAIL-SETUP.md`) | identity |
| `audit_checkpoint` | 00:15 hằng ngày | Tính Merkle root theo CLB, ký, ghi `audit_checkpoints` | M5 |
| `billing_reconcile` | 02:00 hằng ngày | Đối chiếu trạng thái gói với Google Play và App Store | M14 |

## 2. Sự kiện miền (outbox)
- Service gọi `events.publish(SomeEvent(...))`. Sự kiện được ghi vào `outbox_events` **trong cùng transaction** với dữ liệu nghiệp vụ.
- `outbox_relay` chuyển sự kiện cho các handler đã đăng ký: `NotificationService.on_event`, `EloService` (qua job), `RealtimeHub.broadcast`, `AuditService` (một số sự kiện).
- **Đảm bảo:** mỗi sự kiện được giao *ít nhất một lần*, nên mọi handler phải idempotent (chống trùng theo `event.id` hoặc `dedupe_key`).
- Danh sách sự kiện đầy đủ: xem mục "Sự kiện phát" của từng module trong [MODULES.md](MODULES.md).
- **Ngoại lệ:** `ScoreUpdated` (từng điểm) **không** đi qua outbox mà publish thẳng lên Redis để giữ độ trễ thấp. Điểm vẫn được ghi bền vững trong `score_events`.

## 3. Push notification (FCM HTTP v1)
- Gửi một luồng cho cả hai nền tảng: FCM tự chuyển sang APNs cho iOS. Lấy `push_token` từ `devices`, mỗi người có thể có nhiều thiết bị.
- **Payload:** `notification{title, body}` kèm `data{type, deep_link, notification_id}`. Cài đặt cho Android: `android.collapse_key`, `priority` HIGH/NORMAL. Cài đặt cho iOS: `apns.headers.apns-collapse-id`, `apns-priority` 10/5, `interruption-level` (time-sensitive cho nhắc buổi sắp bắt đầu).
- Token trả lỗi `UNREGISTERED` thì xoá khỏi `devices`.
- Deep link dạng `smashclub://sessions/{id}` hoặc `https://smashclub.app/s/{code}`. Phía Flutter map sang route của go_router (F11).

## 4. Đối soát VietQR (ngân hàng)
- **Mô hình:** app **không giữ tiền**. Thành viên chuyển khoản vào tài khoản thật của CLB, kèm nội dung `SMQ7 <mã>`. Một **dịch vụ báo Có** đọc biến động số dư của tài khoản đó rồi gọi webhook về backend.
- Dịch vụ cần cung cấp đủ: chữ ký webhook, `provider_txn_id` duy nhất, nội dung chuyển khoản, số tiền. Khi chọn nhà cung cấp phải thẩm định thêm điều khoản pháp lý và ủy quyền đọc giao dịch.
- Adapter `integrations/bank_provider.py` gồm `verify_signature(headers, body)` và `parse(body) -> BankTxn`, chạy được ở chế độ `mock` khi dev.
- Endpoint `POST /webhooks/bank/{provider}`:
  1. kiểm chữ ký;
  2. upsert `bank_transactions`;
  3. gọi `ReconciliationService.ingest`;
  4. luôn trả 200 nhanh (dưới 1 giây), phần xử lý nặng đẩy sang job.
- **Dự phòng:** Thủ quỹ xác nhận thủ công (UC-08-04). Với gói Miễn phí, nếu chốt quyết định D-01, đây là cách duy nhất.
- **Sinh mã QR:** server trả chuỗi EMVCo/VietQR (BIN ngân hàng, STK, số tiền, nội dung) hoặc dữ liệu để client tự vẽ QR. Không gọi API bên thứ ba để tạo ảnh QR.

## 5. OTP (SMS và Zalo)
- Interface `integrations/sms.py` (`send(phone, text)`) và `zalo.py` (gửi qua ZNS template). Chọn nhà cung cấp SMS có brandname đã đăng ký với nhà mạng.
- Nội dung không chứa link, chỉ có mã: `SmashClub: Ma xac thuc cua ban la 482916. Hieu luc 5 phut. Khong chia se ma nay.`
- Khi dev, `SMS_PROVIDER=console` in mã ra log. Môi trường staging có danh sách SĐT test dùng mã cố định.

## 6. Thanh toán trong app (F12)
| | Google Play | App Store |
|---|---|---|
| Xác thực mua | `purchases.subscriptionsv2.get(packageName, token)` | App Store Server API `GET /inApps/v1/subscriptions/{originalTransactionId}` |
| Thông báo trạng thái | RTDN qua Cloud Pub/Sub push đến `POST /webhooks/google-play` (kiểm JWT OIDC) | App Store Server Notifications v2 đến `POST /webhooks/app-store` (kiểm chữ ký JWS `signedPayload`) |
| Bắt buộc | **Acknowledge trong 3 ngày**, nếu không Google tự hoàn tiền | Gắn `appAccountToken` vào `club_id` để tránh gán nhầm CLB |
| Gói | `club_pro`, base plan `monthly` / `yearly`, offer `trial-30d` | Nhóm subscription `club_pro`, cùng 2 sản phẩm tương ứng |

Entitlement gắn theo **CLB**, không theo người mua (F12). Khi người mua rời CLB, gói vẫn chạy đến hết kỳ.

## 7. Lưu trữ media (S3 tương thích)
- **Bucket:** `media-private` (ảnh và video trong CLB, chứng từ quỹ), chỉ truy cập qua URL ký có hạn 1 giờ; `media-public` (ảnh đại diện CLB và sân).
- **Đường dẫn khoá:** `clubs/{club_id}/posts/{yyyy}/{mm}/{uuid}.{ext}`, `funds/{fund_id}/receipts/{uuid}.jpg`, `users/{user_id}/avatar/{uuid}.webp`.
- **Vòng đời:** chứng từ quỹ giữ 10 năm. Media của bài đã xoá thì xoá sau 30 ngày. File upload mà không finalize thì xoá sau 24 giờ.
- Khi dev, MinIO chạy trong Docker Compose (cổng 9000 và 9001).

## 8. Đăng nhập Google và Facebook
- **Google:** kiểm `id_token` (JWKS của Google; `aud` thuộc `GOOGLE_CLIENT_ID` (nhiều client cách nhau dấu phẩy), gồm client của Android, iOS và web).
- **Facebook Android (access token):** Graph `debug_token` bằng app token `APP_ID|APP_SECRET` (token hợp lệ và đúng App ID), rồi `/me` kèm `appsecret_proof`. Email Graph trả về là email Facebook đã xác nhận.
- **Facebook iOS (Limited Login):** `authentication_token` là JWT OIDC, kiểm offline bằng JWKS `https://limited.facebook.com/.well-known/oauth/openid/jwks/`, `iss` = `https://www.facebook.com`, `aud` = App ID, `exp`, `nonce` (bắt buộc). Email trong token coi là chưa xác minh.
- Sign in with Apple **không dùng** (quyết định 23/11/2026).
