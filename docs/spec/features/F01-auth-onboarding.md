# F01 · Xác thực & Onboarding

> **Ưu tiên:** P0 (UC-01-01 … UC-01-06), P1 (UC-01-07).
> Liên kết: [README](../README.md) · [USE-CASES §F01](../USE-CASES.md#f01--xác-thực--onboarding) · [ERD §2](../ERD.md#2-danh-tính--hồ-sơ) · [IA](../../design/IA.md) · [CANON](../../design/CANON.md#đăng-nhập-onboarding-và-tài-khoản)
> Phiên bản 1.0 · 19/11/2026 · Bản nháp để review.

## 1. Mục tiêu & phạm vi
**Mục tiêu.** Người dùng mới vào được Trang chủ trong **≤ 90 giây** (3 bước: xác thực → hồ sơ chơi cầu → tham gia CLB). Người cũ đăng nhập lại trong ≤ 20 giây. Tài khoản an toàn trước dò OTP, SMS pumping và đánh cắp token.

| Trong phạm vi | Giai đoạn |
|---|---|
| Đăng nhập / đăng ký bằng SĐT Việt Nam (+84) và OTP 6 số qua SMS | P0 |
| Gửi lại OTP, kênh dự phòng Zalo (ZNS) | P0 |
| Đăng nhập Google và Facebook (Android, iOS; Facebook iOS dùng Limited Login) | P0 |
| Hợp nhất danh tính khi trùng SĐT hoặc email | P0 (luồng cơ bản), P1 (liên kết trong Cài đặt) |
| Onboarding bước 2 (hồ sơ chơi cầu, Elo khởi điểm) và bước 3 (vào CLB) | P0 |
| JWT access 15 phút, refresh token xoay vòng, đăng xuất, đăng xuất mọi thiết bị | P0 |
| Đăng ký thiết bị và push token (FCM, APNs qua FCM) | P0 |
| Liên kết / huỷ liên kết phương thức đăng nhập | P1 |
| Danh sách thiết bị đang đăng nhập, đăng xuất từng thiết bị | P1 |

> **Quyết định 23/11/2026:** đăng nhập chỉ gồm **SĐT + OTP, Google, Facebook**. Bỏ Sign in with Apple và email + mật khẩu (đã từng làm, đã gỡ ở migration 0012). Rủi ro App Store 4.8: xem D-06.

**Ngoài phạm vi:** mật khẩu, đăng nhập email + mật khẩu (app không dùng mật khẩu); Sign in with Apple; Zalo OAuth; SĐT nước ngoài (P2); hợp nhất hai tài khoản **đều đã có dữ liệu** (xử lý thủ công qua hỗ trợ); passkey (P2).

## 2. Actor & quyền
Quyền ở module này là **quyền cấp tài khoản** (chủ thể là chính người dùng), không gắn CLB. Quyền theo CLB thuộc F04.

| Actor | Permission key | Ghi chú |
|---|---|---|
| Khách | `auth.otp.request`, `auth.otp.verify`, `auth.social.login` | Bị rate-limit theo SĐT, IP, thiết bị |
| Người chơi mới (chưa có `player_profiles.onboarded_at`) | `onboarding.profile.submit`, `onboarding.complete` | Mọi API khác trả `ONBOARDING_REQUIRED` (trừ `/auth/*`, `/me/devices`, `/invites/{code}`) |
| Người chơi | `auth.session.refresh`, `auth.session.revoke`, `auth.session.revoke_all`, `device.register` | Chỉ trên phiên của chính mình |
| Người chơi | `auth.identity.link`, `auth.identity.unlink` | `unlink` bắt buộc step-up (UC-04-05) |
| Hệ thống | `auth.session.purge` | Job dọn phiên hết hạn, OTP cũ |

## 3. Use case chi tiết

### UC-01-01 · Đăng nhập / đăng ký bằng số điện thoại + OTP
- **Mô tả:** Khách nhập SĐT, nhận OTP 6 số, xác thực. Nếu SĐT chưa có tài khoản thì tạo mới (đăng ký và đăng nhập là một luồng).
- **Actor:** Khách. **Ưu tiên:** P0.
- **Tiền điều kiện:** App đã cài, có mạng. Thiết bị chưa có phiên hợp lệ.
- **Kích hoạt:** Bấm "Nhận mã OTP" ở `auth/login`.

**Luồng chính**
1. Người dùng nhập 9 số sau `+84`. App tự bỏ số `0` hoặc `84` ở đầu, định dạng `912 345 386`. Nút "Nhận mã OTP" chỉ bật khi đủ 9 số.
2. App gọi `POST /auth/otp/request {phone_e164:"+84912345386", channel:"sms"}` kèm token App Check (Play Integrity / App Attest).
3. Server chuẩn hoá E.164, kiểm tra đầu số di động VN (BR-01-02), kiểm tra rate-limit (BR-01-05), tạo `otp_challenges` (`code_hash`, `channel='sms'`, `attempts=0`, `expires_at=now()+5 phút`) và gửi SMS.
4. Server trả `{challenge_id, expires_at, resend_after_s:60, masked:"+84 912 ••• 386"}`. **Không** cho biết SĐT đã có tài khoản hay chưa (BR-01-07).
5. App mở `auth/otp`: hiện SĐT che, đồng hồ "Gửi lại mã sau 01:00", bàn phím số, nút "DÁN", tự điền OTP (Android SMS Retriever / iOS `oneTimeCode`).
6. Người dùng nhập đủ 6 số; app tự gửi `POST /auth/otp/verify {challenge_id, code, device}` sau 220 ms.
7. Server so khớp hằng-thời-gian, đặt `consumed_at`, tìm `users` theo `phone_e164`:
   - Có: đăng nhập.
   - Chưa có: tạo `users(status='active')`, `user_identities(provider='phone', provider_uid=phone_e164)`, `user_settings` mặc định (BR-02-xx ở F02).
8. Server tạo `auth_sessions` và upsert `devices`, trả `{access_token, refresh_token, user, is_new_user, onboarding_step}`.
9. App hiện "Đã xác thực", chuyển tới `onboarding/profile-setup` nếu `onboarding_step='profile'`, ngược lại tới `/home` (hoặc deep link đang chờ, BR-01-21).

**Luồng thay thế / ngoại lệ**
- **A1 · Đổi số:** bấm "Đổi số" → quay lại `auth/login` với số đã điền; challenge cũ bị bỏ (không huỷ, tự hết hạn).
- **A2 · Dán mã:** "DÁN" lấy 6 chữ số đầu tiên trong clipboard.
- **A3 · Người dùng đã bị đình chỉ:** tạo phiên bị từ chối `ACCOUNT_SUSPENDED` (403), hiện liên hệ hỗ trợ.
- **E1 · SĐT sai định dạng / không phải đầu số di động VN:** `PHONE_INVALID` (422).
- **E2 · Vượt rate-limit:** `OTP_RATE_LIMITED` (429, `details.retry_after_s`). App hiện thời gian chờ.
- **E3 · Mã sai:** `OTP_INVALID` (400, `details.attempts_left`). Ô OTP rung, viền đỏ "Mã không đúng, vui lòng thử lại", xoá 6 ô.
- **E4 · Hết 5 lần thử:** `OTP_TOO_MANY_ATTEMPTS` (400); challenge vô hiệu; người dùng phải xin mã mới.
- **E5 · Quá 5 phút:** `OTP_EXPIRED` (400); app gợi ý "Gửi lại".
- **E6 · SĐT bị khoá tạm:** `PHONE_LOCKED` (423, `details.locked_until`) sau 3 challenge liên tiếp bị vô hiệu (BR-01-06).
- **E7 · Nhà mạng lỗi:** `SMS_DELIVERY_FAILED` (502) → app đề xuất "Gửi lại qua Zalo".
- **E8 · App Check thất bại:** `CLIENT_ATTESTATION_FAILED` (403); app yêu cầu cập nhật hoặc giải CAPTCHA dự phòng.

- **Hậu điều kiện:** có `auth_sessions` hợp lệ; `devices.last_active_at` cập nhật; `users.last_seen_at=now()`.
- **Quy tắc:** BR-01-01 … BR-01-09, BR-01-14, BR-01-21.
- **Màn hình:** `badmintonhub-fe/prototype/pages/auth/login.html` (`/login`), `auth/otp.html` (`/login/otp`).
- **API:** `POST /api/v1/auth/otp/request`, `POST /api/v1/auth/otp/verify`.

### UC-01-02 · Đăng nhập bằng Google / Facebook
- **Mô tả:** Đăng nhập bằng tài khoản Google hoặc Facebook, không cần OTP.
- **Actor:** Khách. **Ưu tiên:** P0.
- **Tiền điều kiện:** Android: Google Play Services (hoặc Credential Manager) cho Google; app Facebook hoặc trình duyệt cho Facebook.
- **Kích hoạt:** Bấm "Tiếp tục với Google" hoặc "Tiếp tục với Facebook" ở `auth/login` hoặc `onboarding/splash`.

**Luồng chính**
1. App sinh `nonce` ngẫu nhiên (32 byte), gửi `sha256(nonce)` cho SDK nhà cung cấp.
2. SDK trả token:
   - Google: `id_token` (JWT).
   - Facebook Android: `access_token` thường.
   - Facebook iOS (Limited Login, mặc định từ iOS 17 khi không bật theo dõi quảng cáo): `authentication_token` dạng JWT OIDC, có `nonce`.
3. App gọi `POST /auth/social {provider, token, nonce?, full_name?, device}` (nonce bắt buộc với Facebook Limited Login).
4. Server xác minh:
   - Google và Facebook Limited Login: chữ ký JWKS, `iss`, `aud` (client id hoặc App ID của mình), `exp`, `nonce`.
   - Facebook access token: Graph `debug_token` (hợp lệ và đúng App ID) rồi `/me` kèm `appsecret_proof`.
5. Tìm `user_identities(provider, provider_uid=sub)`:
   - Có → đăng nhập.
   - Chưa có → áp dụng bảng hợp nhất (BR-01-10). Nếu không trùng ai: tạo `users` (`email` = email đã xác minh; email chưa xác minh thì không lưu), `user_identities`, `user_settings`; lưu `full_name` vào `player_profiles.full_name` nếu có.
6. Trả token như UC-01-01 bước 8.

**Luồng thay thế / ngoại lệ**
- **A1 · Trùng email với tài khoản có SĐT:** server trả `ACCOUNT_LINK_REQUIRED` (409, `details.link_token`, `details.masked_phone`). App mở `auth/otp` để xác thực SĐT của tài khoản đó; thành công thì liên kết danh tính và đăng nhập (BR-01-10 dòng 4).
- **A2 · Người dùng huỷ hộp thoại SDK:** không gọi API, ở lại màn login, không hiện lỗi.
- **E1 · Token sai / hết hạn / sai nonce:** `SOCIAL_TOKEN_INVALID` (401).
- **E2 · Facebook không trả email** (người dùng không cấp quyền, hoặc tài khoản đăng ký bằng SĐT): vẫn tạo tài khoản, không có email; email Facebook Limited Login luôn coi là **chưa xác minh** nên không dùng để hợp nhất.
- **E3 · Tài khoản bị đình chỉ:** `ACCOUNT_SUSPENDED`.

- **Hậu điều kiện:** như UC-01-01.
- **Quy tắc:** BR-01-10 … BR-01-13.
- **Màn hình:** `auth/login.html`, `onboarding/splash.html`.
- **API:** `POST /api/v1/auth/social`, `POST /api/v1/auth/link/confirm`.

### UC-01-03 · Gửi lại OTP (SMS, Zalo)
- **Mô tả:** Người dùng chưa nhận mã có thể gửi lại sau 60 giây qua SMS hoặc Zalo.
- **Actor:** Khách. **Ưu tiên:** P0.
- **Tiền điều kiện:** Có `challenge_id` còn hiệu lực hoặc vừa hết hạn ≤ 30 phút.
- **Kích hoạt:** Bấm "Gửi lại" hoặc "Gửi lại qua Zalo" ở `auth/otp` khi đồng hồ về `00:00`.

**Luồng chính**
1. Đồng hồ đếm ngược 60 giây kể từ lần gửi gần nhất; hai nút bị khoá khi đang đếm.
2. Người dùng chọn kênh; app gọi `POST /auth/otp/resend {challenge_id, channel:"sms"|"zalo"}`.
3. Server kiểm tra ≥ 60 giây từ lần gửi trước, số lần gửi lại của challenge ≤ 3, rate-limit SĐT/IP (BR-01-05).
4. Server sinh **mã mới**, thay `code_hash`, đặt lại `expires_at=now()+5 phút`, cập nhật `channel`. **Không** đặt lại `attempts` (BR-01-04). Mã cũ mất hiệu lực ngay.
5. Trả `{expires_at, resend_after_s:60}`; app khởi động lại đồng hồ và toast "Đã gửi mã mới qua Zalo".

**Luồng thay thế / ngoại lệ**
- **A1 · Challenge đã hết hạn > 30 phút:** app tự gọi `otp/request` mới.
- **E1 · Bấm sớm:** `OTP_RESEND_TOO_SOON` (429, `details.retry_after_s`).
- **E2 · Quá 3 lần gửi lại trong một challenge hoặc vượt hạn mức SĐT:** `OTP_RATE_LIMITED`.
- **E3 · SĐT không có Zalo / ZNS lỗi:** `CHANNEL_UNAVAILABLE` (422, `details.fallback:"sms"`); app ẩn nút Zalo cho lần sau.

- **Hậu điều kiện:** challenge có mã mới, hạn mới.
- **Quy tắc:** BR-01-03, BR-01-04, BR-01-05, BR-01-08.
- **Màn hình:** `auth/otp.html`.
- **API:** `POST /api/v1/auth/otp/resend`.

### UC-01-04 · Khai báo hồ sơ chơi cầu
- **Mô tả:** Onboarding bước 2/3. Người chơi mới chọn trình độ tự đánh giá (Elo khởi điểm), nội dung thi đấu, tay thuận, khu vực, khung giờ.
- **Actor:** Người chơi mới. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã đăng nhập; `player_profiles.onboarded_at IS NULL`.
- **Kích hoạt:** Tự động sau xác thực khi `onboarding_step='profile'`.

**Luồng chính**
1. Màn `onboarding/profile-setup` hiện thanh tiến trình bước 2/3.
2. Nếu chưa có `player_profiles.full_name` (đăng nhập bằng SĐT, hoặc Facebook không trả tên), hiện thêm trường **Họ và tên** bắt buộc (BR-01-16).
3. Người dùng chọn **một** mức trình độ (bắt buộc): Mới chơi 1.000 · Phong trào 1.200 · Khá 1.350 · Thi đấu 1.500. Thẻ "Elo khởi điểm" đếm số và hiện hạng suy ra (1.350 → Vàng III).
4. Chọn nội dung thi đấu (nhiều): Đơn nam `MS`, Đôi nam `MD`, Đôi nam nữ `XD`, Đơn nữ `WS`, Đôi nữ `WD`.
5. Chọn tay thuận: phải `right` / trái `left`.
6. Chọn khu vực hay chơi (nhiều, tối đa 5 mã quận/huyện), nút "Khu vực khác" mở danh sách đầy đủ của tỉnh/thành.
7. Chọn khung giờ rảnh (nhiều): `early` 05:30–07:30, `noon` 11:30–13:30, `evening` 18:00–22:00, `weekend` T7 & CN.
8. Bấm "Tiếp tục" → `PUT /me/onboarding/profile`.
9. Server ghi `player_profiles` (`self_assessed_rating`, `events`, `handedness`, `areas`, `time_slots`, `onboarded_at=now()`), tạo `player_ratings` cho mùa hiện tại (`rating=self_assessed_rating`, `peak_rating` bằng nhau, `games_played=0`, `wins=0`, `provisional_left=5`) (BR-01-17).
10. App chuyển tới `onboarding/join-club`.

**Luồng thay thế / ngoại lệ**
- **A1 · Bỏ qua:** chỉ ẩn các trường tuỳ chọn; trình độ vẫn phải có. Nếu người dùng bấm "Bỏ qua" mà chưa chọn mức, server dùng **1.200 (Phong trào)** và đánh dấu để nhắc hoàn thiện ở `profile/profile` (BR-01-18).
- **A2 · Đổi mức sau onboarding:** được phép tới khi chơi trận xếp hạng đầu tiên trong mùa (`games_played=0`), xem F02 BR-02-05.
- **E1 · Mức không thuộc {1000,1200,1350,1500}:** `VALIDATION_ERROR` (422, `details.field="self_assessed_rating"`).
- **E2 · Họ tên < 2 hoặc > 50 ký tự, chứa từ bị cấm:** `VALIDATION_ERROR` (`field="full_name"`).
- **E3 · Gọi lại khi đã onboarded:** `ALREADY_ONBOARDED` (409); app tới `/home`.

- **Hậu điều kiện:** `onboarded_at` có giá trị; người dùng có Elo mùa hiện tại, nhãn "tạm" trong 5 trận đầu.
- **Quy tắc:** BR-01-16 … BR-01-19.
- **Màn hình:** `onboarding/profile-setup.html` (`/onboarding/profile`).
- **API:** `PUT /api/v1/me/onboarding/profile`, `GET /api/v1/tiers`.

### UC-01-05 · Chọn cách vào CLB khi onboarding
- **Mô tả:** Bước 3/3. Bốn lựa chọn: quét QR / nhập mã mời, chọn CLB gợi ý, tạo CLB mới, hoặc bỏ qua.
- **Actor:** Người chơi mới. **Ưu tiên:** P0.
- **Tiền điều kiện:** Đã hoàn thành UC-01-04.
- **Kích hoạt:** Tự động sau UC-01-04.

**Luồng chính**
1. Màn `onboarding/join-club` hiện tiến trình 67% → 100%.
2. App gọi `GET /clubs/suggestions?context=onboarding` (F03) để lấy tối đa 5 CLB gợi ý.
3. Người dùng chọn một trong:
   - **3a. Nhập mã:** 6 ô, chỉ nhận ký tự thuộc bảng 32 ký tự `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`; đủ 6 ký tự thì tự mở `/c/:code` (`club/club-join`), ví dụ `Q7SMSH`. Hoặc "Mở camera quét QR" → `/scan`.
   - **3b. Gợi ý:** bấm "Xem" ở thẻ CLB (ví dụ *Badminton Thủ Đức Club*, 42 TV, Mở) → `club-join`.
   - **3c. Tạo CLB mới** → `/clubs/new` (UC-03-02).
   - **3d. "Để sau, xem Trang chủ trước"** → `/home`.
4. Bấm "Hoàn tất & vào Trang chủ" gọi `POST /me/onboarding:complete {club_choice:"code|suggestion|create|skip"}` (chỉ để đo phễu), rồi tới `/home`.

**Luồng thay thế / ngoại lệ**
- **A1 · Có deep link mời đang chờ** (người dùng mở `/s/8QXK2M` khi chưa đăng nhập): bỏ qua bước 3, mở thẳng `session-join` hoặc `club-join` của mã đó (BR-01-21).
- **A2 · Ký tự không hợp lệ** (O, I, 0, 1, chữ thường được tự viết hoa): ô rung, toast "Mã chỉ gồm chữ in hoa và số, không có O, I, 0, 1".
- **E1 · Mã không tồn tại / hết hạn / bị huỷ:** `INVITE_NOT_FOUND` / `INVITE_EXPIRED` / `INVITE_REVOKED` (F10), màn lỗi thân thiện.
- **E2 · Tra mã quá 10 lần/phút/IP:** `INVITE_LOOKUP_RATE_LIMITED` (429, ERD I-10).
- **E3 · Không có CLB gợi ý:** ẩn mục gợi ý, giữ 3 lựa chọn còn lại.

- **Hậu điều kiện:** người dùng ở Trang chủ, hoặc đã gửi yêu cầu / vào CLB qua F03/F10.
- **Quy tắc:** BR-01-20, BR-01-21; F03, F10.
- **Màn hình:** `onboarding/join-club.html` (`/onboarding/club`), `invite/scan.html`, `club/club-join.html`, `club/club-create.html`.
- **API:** `GET /api/v1/clubs/suggestions`, `GET /api/v1/invites/{code}`, `POST /api/v1/me/onboarding:complete`.

### UC-01-06 · Làm mới phiên / đăng xuất / đăng xuất mọi thiết bị
- **Mô tả:** App tự làm mới access token; người dùng đăng xuất thiết bị hiện tại hoặc mọi thiết bị.
- **Actor:** Người chơi. **Ưu tiên:** P0.
- **Tiền điều kiện:** Có phiên.
- **Kích hoạt:** (a) access token còn ≤ 60 giây hoặc API trả `TOKEN_EXPIRED`; (b) bấm "Đăng xuất" ở `profile/settings` hoặc `profile/profile`; (c) bấm "Đăng xuất mọi thiết bị".

**Luồng chính (a) làm mới**
1. Interceptor dio khoá đơn (single-flight): chỉ một request `POST /auth/refresh {refresh_token}`, các request khác chờ.
2. Server tìm `auth_sessions` theo `refresh_token_hash`, kiểm tra `revoked_at IS NULL`, `expires_at > now()`, tuổi phiên ≤ 180 ngày.
3. Server sinh refresh token mới, thay hash, gia hạn `expires_at=now()+30 ngày`, trả cặp token mới (BR-01-22).
4. App lưu refresh token vào Keychain / Android Keystore (`flutter_secure_storage`), phát lại các request đang chờ.

**Luồng chính (b) đăng xuất**
1. Sheet "Đăng xuất khỏi SmashClub?" với ghi chú "Slot của bạn ở buổi tối nay vẫn được giữ." và nút "Ở lại" / "Đăng xuất".
2. App gọi `POST /auth/logout`; server đặt `auth_sessions.revoked_at=now()`, xoá `devices.push_token` của thiết bị (BR-01-26).
3. App xoá token, cache nhạy cảm (sổ quỹ, lịch sử tìm kiếm), về `/login`.

**Luồng chính (c) đăng xuất mọi thiết bị**
1. Xác nhận "Đăng xuất khỏi tất cả N thiết bị?".
2. `POST /auth/logout-all` → thu hồi mọi `auth_sessions` của user, xoá push token mọi thiết bị, đưa `sid` vào danh sách thu hồi Redis 15 phút (BR-01-24).
3. Gửi thông báo `security_logout_all` (F11) qua email nếu có. App hiện tại về `/login`.

**Luồng thay thế / ngoại lệ**
- **A1 · Offline khi đăng xuất:** app xoá token cục bộ ngay, xếp hàng gọi `logout` khi có mạng (phiên vẫn hết hạn tự nhiên).
- **A2 · Phiên trên thiết bị khác bị thu hồi:** request tiếp theo nhận `SESSION_REVOKED` (401), app về `/login` với toast "Phiên đăng nhập đã kết thúc".
- **E1 · Refresh token không hợp lệ / hết hạn:** `REFRESH_TOKEN_INVALID` (401) → về `/login`.
- **E2 · Phát hiện dùng lại refresh token cũ:** `REFRESH_TOKEN_REUSED` (401), thu hồi phiên đó, gửi `security_token_reuse` (BR-01-23).
- **E3 · Tài khoản bị đình chỉ / đã xoá:** `ACCOUNT_SUSPENDED` / `ACCOUNT_DELETED`.

- **Hậu điều kiện:** phiên mới hoặc phiên bị thu hồi; thiết bị không còn nhận push.
- **Quy tắc:** BR-01-22 … BR-01-27.
- **Màn hình:** `profile/settings.html` (`/me/settings`), `profile/profile.html` (`/me`).
- **API:** `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout`, `POST /api/v1/auth/logout-all`, `GET /api/v1/me/auth-sessions`, `DELETE /api/v1/me/auth-sessions/{id}`, `PUT /api/v1/me/devices/{installation_id}`.

### UC-01-07 · Liên kết hoặc huỷ liên kết phương thức đăng nhập
- **Mô tả:** Người chơi thêm Google / Facebook / SĐT vào tài khoản, hoặc gỡ một phương thức.
- **Actor:** Người chơi. **Ưu tiên:** P1.
- **Tiền điều kiện:** Đã đăng nhập.
- **Kích hoạt:** Mục tài khoản ở `profile/settings` (dòng "+84 912 ••• 386 · Google").

**Luồng chính (liên kết)**
1. Màn "Phương thức đăng nhập" liệt kê `user_identities` (SĐT, Google, Facebook) và ngày `linked_at`.
2. Chọn "Liên kết Google" → SDK → `POST /me/identities {provider:"google", id_token, nonce}`.
3. Liên kết SĐT: `POST /auth/otp/request {purpose:"link_phone"}` → OTP → `POST /me/identities {provider:"phone", challenge_id, code}`.
4. Server tạo `user_identities`, ghi nhật ký bảo mật, gửi `security_identity_linked`.

**Luồng chính (huỷ liên kết)**
1. Bấm "Gỡ" ở một phương thức → step-up (UC-04-05, `purpose='identity.unlink'`).
2. `DELETE /me/identities/{id}` kèm `step_up_id`. Server xoá bản ghi.

**Luồng thay thế / ngoại lệ**
- **A1 · Đổi SĐT:** = liên kết SĐT mới (OTP) rồi gỡ SĐT cũ; `users.phone_e164` cập nhật theo SĐT mới.
- **E1 · Danh tính thuộc tài khoản khác có dữ liệu:** `IDENTITY_IN_USE` (409). Nếu tài khoản kia "rỗng" thì hợp nhất (BR-01-10 dòng 6).
- **E2 · Gỡ phương thức cuối cùng:** `LAST_IDENTITY` (409).
- **E3 · Thiếu / hết hạn step-up:** `STEP_UP_REQUIRED` (403).

- **Hậu điều kiện:** danh sách danh tính thay đổi; phiên hiện tại giữ nguyên.
- **Quy tắc:** BR-01-10, BR-01-11, BR-01-28.
- **Màn hình:** `profile/settings.html` (cần thêm màn con, xem §11).
- **API:** `GET/POST /api/v1/me/identities`, `DELETE /api/v1/me/identities/{id}`.

## 4. Quy tắc nghiệp vụ
| ID | Quy tắc | Lý do |
|---|---|---|
| BR-01-01 | OTP gồm **6 chữ số**, sinh bằng CSPRNG, hiệu lực **5 phút** | CANON; cân bằng tiện và an toàn |
| BR-01-02 | Chỉ nhận SĐT di động VN: `+84` + 9 số, đầu số `3/5/7/8/9`. Chuẩn hoá E.164 trước khi lưu | Tránh SMS quốc tế đắt, chống SMS pumping |
| BR-01-03 | Gửi lại sớm nhất sau **60 giây**; tối đa **3 lần gửi lại** trong một challenge | CANON; giới hạn chi phí SMS |
| BR-01-04 | Mỗi challenge tối đa **5 lần nhập sai**; gửi lại **không** đặt lại số lần sai; mã cũ mất hiệu lực khi có mã mới | Không cho brute-force bằng cách gửi lại liên tục (10⁶ tổ hợp / 5 lần) |
| BR-01-05 | Hạn mức gửi OTP: **5 lần/giờ** và **10 lần/24 giờ** mỗi SĐT; **20 lần/giờ** mỗi IP; **10 lần/giờ** mỗi thiết bị. Đếm bằng Redis sliding window | Chống spam, SMS pumping, dò tài khoản |
| BR-01-06 | **3 challenge liên tiếp** bị vô hiệu vì nhập sai → khoá SĐT **30 phút** (`PHONE_LOCKED`); lần khoá thứ 2 trong 24 giờ → 24 giờ | Chống brute-force phân tán qua nhiều challenge |
| BR-01-07 | `otp/request` luôn trả cùng một dạng phản hồi dù SĐT có tài khoản hay chưa; `is_new_user` chỉ trả sau verify | Chống dò SĐT (enumeration) |
| BR-01-08 | `code_hash = HMAC-SHA256(pepper, challenge_id ‖ code)`; so sánh hằng-thời-gian; không log mã OTP | 6 số dễ bẻ offline nếu chỉ băm thường |
| BR-01-09 | Sau 3 lần gửi/giờ từ một IP hoặc App Check thất bại, bắt buộc CAPTCHA dự phòng | Bot không có attestation hợp lệ |
| BR-01-10 | **Hợp nhất danh tính** theo bảng: (1) SĐT chưa có → tạo mới; (2) SĐT đã có → đăng nhập; (3) `provider_uid` đã có → đăng nhập; (4) social mới mà **email đã xác minh** trùng `users.email` → `ACCOUNT_LINK_REQUIRED`, phải OTP SĐT của tài khoản đó rồi mới liên kết; nếu tài khoản đó không có SĐT → yêu cầu đăng nhập bằng phương thức cũ; (5) email chưa xác minh (kể cả email Facebook Limited Login) → không dùng để khớp; (6) liên kết danh tính đang thuộc tài khoản khác: chỉ cho hợp nhất khi tài khoản kia **rỗng** (chưa onboarded, không CLB, không trận, không bút toán), tài khoản rỗng bị đánh dấu `deleted`; còn lại `IDENTITY_IN_USE` | Không bao giờ hợp nhất im lặng: tránh chiếm tài khoản qua email |
| BR-01-11 | `UNIQUE (provider, provider_uid)` trên `user_identities`; một user tối đa 1 danh tính mỗi provider | Tránh trùng |
| BR-01-12 | *(Đã bỏ 23/11/2026: Sign in with Apple.)* Facebook trên iOS dùng Limited Login; app gửi `sha256(nonce)` cho SDK và nonce gốc cho server | Facebook iOS 17+ không trả access token thường khi không bật ATT |
| BR-01-13 | *(Đã bỏ 23/11/2026.)* Không có nút Apple trên mọi nền tảng | Quyết định phạm vi |
| BR-01-14 | Có **SĐT demo cho App Review / Play review** (cấu hình ẩn, mã cố định, chỉ hoạt động khi bật cờ `review_mode`, giới hạn 1 tài khoản demo) | Reviewer không nhận được SMS VN |
| BR-01-15 | Mọi API (trừ `/auth/*`, `/me/devices`, `/invites/{code}`, `/me/onboarding/*`) trả `ONBOARDING_REQUIRED` (403) khi `onboarded_at IS NULL` | Bảo đảm có Elo trước khi đăng ký buổi, ghép cặp |
| BR-01-16 | `player_profiles.full_name` bắt buộc trước khi xong bước 2, dài 2–50 ký tự, chuẩn hoá NFC, lọc từ cấm; `display_name` mặc định = tên gọi cuối (≤ 20 ký tự) | Danh sách thành viên và BXH cần tên thật |
| BR-01-17 | Elo khởi điểm = `self_assessed_rating` ∈ {1.000 Mới chơi, 1.200 Phong trào, 1.350 Khá, 1.500 Thi đấu}; `provisional_left=5` | CANON; F02 BR-02-01 |
| BR-01-18 | Không chọn sẵn mức trình độ. Bỏ qua thì dùng 1.200 và nhắc hoàn thiện | Tránh lệch Elo do chọn mặc định |
| BR-01-19 | `areas` tối đa 5 mã; `time_slots` ⊆ {`early`,`noon`,`evening`,`weekend`}; `events` ⊆ `event_type` | Dữ liệu dùng cho gợi ý kèo, CLB |
| BR-01-20 | Gợi ý CLB ở bước 3: `clubs.listed=true`, `join_mode IN ('open','approval')`, khu vực trùng `areas`, Elo nằm trong `[elo_min, elo_max]` nếu CLB đặt, ưu tiên lịch trùng `time_slots`; tối đa 5 | Gợi ý phù hợp, không lộ CLB "Chỉ mời" |
| BR-01-21 | Deep link mời (`/s/:code`, `/c/:code`) mở khi chưa đăng nhập được lưu tạm (≤ 24 giờ) và tiếp tục sau khi xác thực + bước 2, bỏ qua bước 3 | Không đánh rơi người được mời |
| BR-01-22 | Access JWT 15 phút (`sub`, `sid`, `iat`, `exp`); refresh token opaque 256 bit, lưu `sha256` ở `auth_sessions.refresh_token_hash`; **xoay vòng mỗi lần dùng**; hết hạn sau **30 ngày không dùng**, tối đa **180 ngày** từ `auth_sessions.created_at` | NFR-05 |
| BR-01-23 | Refresh token vừa bị thay được chấp nhận lại trong **30 giây** (trả cùng token kế tiếp) cho request đồng thời; dùng lại sau đó → thu hồi phiên, `REFRESH_TOKEN_REUSED`, gửi cảnh báo | Phát hiện token bị đánh cắp mà không làm phiền mạng chập chờn |
| BR-01-24 | Đăng xuất mọi thiết bị có hiệu lực ngay với access token còn hạn nhờ danh sách `sid` thu hồi trong Redis (TTL 15 phút) | Không chờ 15 phút |
| BR-01-25 | Tối đa **10 phiên** hoạt động mỗi user; phiên thứ 11 thu hồi phiên `last_active_at` cũ nhất | Giới hạn bề mặt tấn công |
| BR-01-26 | `devices` upsert theo `installation_id` (sinh 1 lần khi cài app); một `push_token` chỉ thuộc **một** user: đăng nhập user khác trên cùng máy thì chuyển token sang user mới; đăng xuất xoá `push_token` | Không gửi nhầm thông báo cho người dùng chung máy |
| BR-01-27 | Đăng nhập trên thiết bị mới (installation chưa từng gắn user) → thông báo `security_new_login` tới các thiết bị khác | Phát hiện truy cập trái phép |
| BR-01-28 | Không gỡ được phương thức đăng nhập cuối cùng; gỡ cần step-up; Chủ nhiệm, Thủ quỹ phải còn ít nhất một SĐT đã xác thực | Step-up OTP và nhắc nợ cần SĐT |
| BR-01-29 | Mọi sự kiện xác thực (đăng nhập, thất bại, khoá, liên kết, gỡ, thu hồi) được ghi log bảo mật cấp tài khoản, giữ 12 tháng | NFR-05, điều tra sự cố |
| BR-01-30 | Màn login hiển thị điều khoản và chính sách quyền riêng tư; ghi nhận phiên bản và thời điểm đồng ý khi tạo tài khoản | Nghị định 13/2023 (F02 §9) |

## 5. Trạng thái & luồng
### 5.1 Đăng nhập bằng OTP
```mermaid
sequenceDiagram
  actor U as Khách
  participant App
  participant API
  participant R as Redis
  participant SMS as SMS / Zalo ZNS
  U->>App: Nhập 912 345 386
  App->>API: POST /auth/otp/request (App Check)
  API->>R: Kiểm tra hạn mức SĐT, IP, thiết bị
  alt Vượt hạn mức
    API-->>App: 429 OTP_RATE_LIMITED
  else Hợp lệ
    API->>API: Tạo otp_challenges, hết hạn sau 5 phút
    API->>SMS: Gửi mã 6 số
    API-->>App: challenge_id, resend_after_s 60
  end
  U->>App: Nhập 6 số
  App->>API: POST /auth/otp/verify
  alt Mã đúng
    API->>API: consumed_at, tìm hoặc tạo users
    API-->>App: access, refresh, onboarding_step
    App->>App: Tới bước 2 hoặc Trang chủ
  else Mã sai
    API-->>App: 400 OTP_INVALID attempts_left
  end
```

### 5.2 Vòng đời một OTP challenge
```mermaid
stateDiagram-v2
  [*] --> pending: Gửi mã
  pending --> pending: Gửi lại sau 60 giây, mã mới
  pending --> pending: Nhập sai, còn lượt
  pending --> consumed: Nhập đúng
  pending --> exhausted: Sai 5 lần
  pending --> expired: Quá 5 phút
  expired --> pending: Gửi lại trong 30 phút
  consumed --> [*]
  exhausted --> [*]
  expired --> [*]
```
Trạng thái suy ra từ cột: `consumed` khi `consumed_at` có giá trị; `exhausted` khi `attempts ≥ 5`; `expired` khi `expires_at < now()`.

### 5.3 Onboarding
```mermaid
stateDiagram-v2
  [*] --> auth: Mở app lần đầu
  auth --> profile: Xác thực xong, chưa onboarded
  auth --> home: Đã onboarded
  profile --> club: Lưu hồ sơ, đặt onboarded_at
  profile --> invite: Có deep link mời đang chờ
  club --> home: Hoàn tất hoặc Để sau
  club --> clubjoin: Nhập mã hoặc chọn gợi ý
  club --> clubcreate: Tạo CLB mới
  invite --> home: Xử lý lời mời xong
  clubjoin --> home: Đã gửi yêu cầu hoặc vào CLB
  clubcreate --> home: Tạo xong
  home --> [*]
```

### 5.4 Refresh token xoay vòng
```mermaid
sequenceDiagram
  participant App
  participant API
  participant DB as auth_sessions
  App->>API: POST /auth/refresh RT1
  API->>DB: Tìm theo sha256 RT1
  alt RT1 là token hiện tại
    API->>DB: Lưu hash RT2, gia hạn 30 ngày
    API-->>App: access mới, RT2
  else RT1 vừa bị thay dưới 30 giây
    API-->>App: Trả lại RT2 đã cấp
  else RT1 cũ hơn
    API->>DB: revoked_at = now
    API-->>App: 401 REFRESH_TOKEN_REUSED
  end
```

## 6. Dữ liệu
| Bảng (ERD) | Dùng cho | Field quan trọng |
|---|---|---|
| `users` | Tài khoản | `phone_e164` (UK, nullable), `email` (citext UK, nullable), `status` (`active`/`suspended`/`deleted`), `last_seen_at`, `deleted_at` |
| `user_identities` | Phương thức đăng nhập | `provider` (`phone`/`google`/`facebook`), `provider_uid`, `linked_at` |
| `otp_challenges` | OTP | `phone_e164`, `code_hash`, `channel` (`sms`/`zalo`), `attempts`, `expires_at`, `consumed_at` |
| `auth_sessions` | Phiên / refresh | `device_id`, `refresh_token_hash`, `expires_at`, `revoked_at`, `created_at` |
| `devices` | Thiết bị, push | `platform` (`ios`/`android`), `push_token`, `app_version`, `last_active_at` |
| `player_profiles` | Bước 2 | `full_name`, `display_name`, `handedness`, `events`, `areas`, `time_slots`, `self_assessed_rating`, `onboarded_at` |
| `player_ratings`, `seasons` | Elo khởi điểm | `rating`, `peak_rating`, `provisional_left` (5), `season_id` của mùa `is_current` |
| `user_settings` | Mặc định khi tạo user | xem F02 §6 |
| `invites`, `club_join_requests` | Bước 3 (F10, F03) | `code`, `target_type` |
| `step_up_challenges` | Gỡ danh tính | `purpose='identity.unlink'`, `method`, `status` |

**Số liệu dẫn xuất**
- `onboarding_step` = `profile` nếu `player_profiles.onboarded_at IS NULL`, ngược lại `done`.
- Hạng hiển thị ở bước 2 = tra `tier_definitions` theo `self_assessed_rating` (1.000 Đồng · 1.200 Bạc II · 1.350 Vàng III · 1.500 Bạch Kim III).
- `attempts_left = 5 − otp_challenges.attempts`.

### Đề xuất bổ sung ERD
| Bảng | Cột / ràng buộc đề xuất | Lý do |
|---|---|---|
| `otp_challenges` | `user_id uuid NULL` (ERD vẽ quan hệ users – otp_challenges nhưng chưa có cột), `purpose text` (`login`/`link_phone`/`step_up`), `send_count int`, `last_sent_at timestamptz`, `ip inet` | BR-01-03, BR-01-05; dùng chung cho step-up |
| `auth_sessions` | `prev_refresh_token_hash text`, `rotated_at timestamptz`, `last_active_at timestamptz`, `ip inet`, `user_agent text` | BR-01-23 phát hiện dùng lại; danh sách thiết bị |
| `devices` | `installation_id uuid UNIQUE`, `timezone text`, `locale text`, `push_token` UNIQUE (partial, khác NULL) | BR-01-26; giờ yên lặng F11 |
| `user_identities` | `provider_email citext`, `email_verified bool` | BR-01-10 (5) |
| `users` | `email_verified_at timestamptz` | Nút "Xác minh" email ở `profile-edit` |
| *(mới)* | Bảng ghi nhận đồng ý: `user_id`, `document` (`terms`/`privacy`/`location`/`marketing`), `version`, `granted_at`, `withdrawn_at` | BR-01-30, Nghị định 13/2023 |
| *(mới)* | Log bảo mật cấp tài khoản (không gắn CLB, `audit_logs.club_id` là bắt buộc theo ngữ cảnh CLB) | BR-01-29 |

## 7. API
Tất cả dưới `/api/v1`, JSON, lỗi dạng `{code, message, details}` kèm `trace_id`. Danh sách dùng cursor (`?cursor=&limit=`, trả `next_cursor`).

| Method | Endpoint | Quyền | Mô tả | Lỗi chính |
|---|---|---|---|---|
| POST | `/auth/otp/request` | Khách | Tạo challenge, gửi OTP (`channel`, `purpose`) | `PHONE_INVALID`, `OTP_RATE_LIMITED`, `PHONE_LOCKED`, `CLIENT_ATTESTATION_FAILED`, `SMS_DELIVERY_FAILED` |
| POST | `/auth/otp/resend` | Khách | Gửi lại mã mới qua `sms`/`zalo` | `OTP_RESEND_TOO_SOON`, `OTP_RATE_LIMITED`, `CHANNEL_UNAVAILABLE`, `OTP_CHALLENGE_NOT_FOUND` |
| GET | `/auth/me` | Người chơi | Thông tin tài khoản của phiên hiện tại | `TOKEN_EXPIRED`, `SESSION_REVOKED` |
| POST | `/auth/otp/verify` | Khách | Xác thực, tạo/đăng nhập user, trả token | `OTP_INVALID`, `OTP_EXPIRED`, `OTP_TOO_MANY_ATTEMPTS`, `ACCOUNT_SUSPENDED` |
| POST | `/auth/social` | Khách | Đăng nhập Google / Facebook; body `{provider, token, nonce?, full_name?, device?}` (Facebook iOS: token Limited Login + nonce bắt buộc) | `SOCIAL_TOKEN_INVALID`, `ACCOUNT_LINK_REQUIRED`, `ACCOUNT_SUSPENDED` |
| POST | `/auth/link/confirm` | Khách có `link_token` | Hoàn tất liên kết sau OTP SĐT (`/auth/otp/request {link_token}` gửi mã tới SĐT của tài khoản) | `LINK_TOKEN_EXPIRED`, `OTP_INVALID` |
| POST | `/auth/refresh` | Có refresh token | Xoay vòng token | `REFRESH_TOKEN_INVALID`, `REFRESH_TOKEN_REUSED`, `SESSION_REVOKED`, `ACCOUNT_DELETED` |
| POST | `/auth/logout` | Người chơi | Thu hồi phiên hiện tại | — |
| POST | `/auth/logout-all` | Người chơi | Thu hồi mọi phiên | — |
| GET | `/me/auth-sessions` | Người chơi | Danh sách thiết bị đang đăng nhập (P1) | — |
| DELETE | `/me/auth-sessions/{id}` | Người chơi | Đăng xuất một thiết bị (P1) | `NOT_FOUND` |
| PUT | `/me/devices/{installation_id}` | Người chơi | Upsert `platform`, `push_token`, `app_version` | `VALIDATION_ERROR` |
| PUT | `/me/onboarding/profile` | Người chơi mới | Lưu bước 2, tạo `player_ratings` | `VALIDATION_ERROR`, `ALREADY_ONBOARDED` |
| POST | `/me/onboarding:complete` | Người chơi | Ghi lựa chọn bước 3 (phễu) | — |
| GET | `/clubs/suggestions?context=onboarding` | Người chơi | Gợi ý CLB (F03) | — |
| GET | `/me/identities` | Người chơi | Danh sách danh tính | — |
| POST | `/me/identities` | Người chơi | Liên kết danh tính (P1) | `IDENTITY_IN_USE`, `SOCIAL_TOKEN_INVALID`, `OTP_INVALID` |
| DELETE | `/me/identities/{id}` | Người chơi + step-up | Gỡ danh tính (P1) | `LAST_IDENTITY`, `STEP_UP_REQUIRED`, `PHONE_REQUIRED_FOR_ROLE` |
| POST | `/me/step-up` · `/me/step-up/{id}:complete` | Người chơi | Xác thực lại bằng OTP (UC-04-05), trả `step_up_token` dùng 1 lần qua header `X-Step-Up-Token` | `PHONE_REQUIRED`, `OTP_INVALID`, `STEP_UP_EXPIRED` |

**Ví dụ** `POST /auth/otp/verify` → `200`
```json
{ "access_token": "eyJ…", "expires_in": 900, "refresh_token": "rt_…",
  "user": { "id": "0193…", "phone_masked": "+84 912 ••• 386" },
  "is_new_user": true, "onboarding_step": "profile" }
```

## 8. Thông báo & sự kiện
| Thông báo (`notifications.type`) | Người nhận | Khi nào |
|---|---|---|
| `security_new_login` | Chính user, các thiết bị khác | Đăng nhập trên installation mới (BR-01-27) |
| `security_logout_all` | Chính user (email nếu có) | Sau `logout-all` |
| `security_token_reuse` | Chính user | Phát hiện dùng lại refresh token |
| `security_identity_linked` / `security_identity_unlinked` | Chính user | UC-01-07 |
| `security_phone_locked` | Chính user (SMS) | Khoá SĐT do nhập sai nhiều |

Chi tiết nội dung, deep link ở [F11 §8](F11-notifications-search.md#8-thông-báo--sự-kiện).

**Event nội bộ (outbox):** `user.registered`, `user.logged_in`, `auth.otp_failed`, `auth.phone_locked`, `auth.session_revoked`, `auth.token_reuse_detected`, `identity.linked`, `identity.unlinked`, `device.registered`, `device.push_token_changed`, `onboarding.profile_completed`, `onboarding.completed {club_choice}`.

## 9. Trường hợp biên & NFR riêng
| Chủ đề | Xử lý |
|---|---|
| **Offline** | Login/OTP cần mạng; hiện `system/offline`. Đã có phiên thì app mở bằng cache (NFR-03), refresh khi có mạng; refresh token hết hạn trong lúc offline → yêu cầu đăng nhập lại khi online |
| **Đồng thời** | Hai request verify cùng mã: `UPDATE … SET consumed_at=now() WHERE id=? AND consumed_at IS NULL` → chỉ 1 thành công, request còn lại `OTP_INVALID`. Tạo user trùng SĐT chặn bằng UK `phone_e164` (bắt lỗi unique và đọc lại) |
| **Refresh song song** | Single-flight ở client + cửa sổ 30 giây ở server (BR-01-23) |
| **Bảo mật** | Refresh token chỉ trong secure storage; không ghi token vào log; TLS 1.2+; certificate pinning cho `/auth/*` (P1); chặn screenshot màn OTP trên Android (`FLAG_SECURE`) không bắt buộc |
| **SMS pumping** | Chỉ +84; App Check; hạn mức IP; cảnh báo khi chi phí SMS/giờ vượt ngưỡng; tạm tắt SMS, chuyển Zalo khi bị tấn công |
| **Quyền riêng tư** | Không trả thông tin tồn tại tài khoản trước verify; SĐT luôn che `+84 912 ••• 386` trên UI; email che `kiet•••@gmail.com` |
| **iOS** | Không có Sign in with Apple (rủi ro review 4.8, xem D-06); Facebook Limited Login; tự điền OTP bằng `textContentType=.oneTimeCode`; Keychain có `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` |
| **Android** | SMS Retriever API (cần hash app trong nội dung SMS: `<#> Ma SmashClub: 482916 … FA+9qCX9VSu`); Credential Manager cho Google; Keystore |
| **Đổi máy** | Cài lại app sinh `installation_id` mới → được coi là thiết bị mới (BR-01-27) |
| **Hiệu năng** | `otp/request` p95 ≤ 300 ms (gửi SMS bất đồng bộ qua ARQ); SMS tới máy p95 ≤ 15 giây |
| **Khả năng tiếp cận** | Ô OTP 6 ô có nhãn đọc "Chữ số 1 trên 6"; đồng hồ đếm ngược đọc mỗi 15 giây |

## 10. Tiêu chí chấp nhận
**UC-01-01**
- *Given* SĐT `+84912345386` chưa có tài khoản, *When* nhập đúng OTP trong 5 phút, *Then* tạo `users`, `user_identities(provider='phone')`, `user_settings`, trả `is_new_user=true`, `onboarding_step='profile'` và app mở `/onboarding/profile`.
- *Given* SĐT đã có tài khoản Tuấn Kiệt đã onboarded, *When* xác thực OTP đúng, *Then* trả `is_new_user=false`, `onboarding_step='done'` và app mở `/home`.
- *Given* đã nhập sai 4 lần, *When* nhập sai lần thứ 5, *Then* trả `OTP_TOO_MANY_ATTEMPTS` và mã đúng nhập sau đó cũng bị từ chối.
- *Given* OTP gửi lúc 10:00:00, *When* nhập đúng mã lúc 10:05:01, *Then* trả `OTP_EXPIRED`.
- *Given* một SĐT đã xin 5 OTP trong 60 phút, *When* xin lần thứ 6, *Then* trả `OTP_RATE_LIMITED` kèm `retry_after_s > 0` và không gửi SMS.

**UC-01-02**
- *Given* máy iOS, *When* đăng nhập Facebook (Limited Login), *Then* app gửi token JWT kèm nonce gốc; server từ chối nếu thiếu nonce, sai nonce, sai App ID hoặc sai `iss`.
- *Given* email Google `kiet…@gmail.com` (đã xác minh) trùng email của tài khoản có SĐT `+84 912 ••• 386`, chưa có danh tính Google, *When* đăng nhập Google, *Then* trả `ACCOUNT_LINK_REQUIRED` với `masked_phone`, không tạo user mới; sau OTP đúng thì danh tính Google được gắn vào tài khoản cũ.
- *Given* `id_token` có `nonce` khác nonce gửi lên, *When* gọi `/auth/social`, *Then* trả `SOCIAL_TOKEN_INVALID`.

**UC-01-03**
- *Given* OTP vừa gửi 45 giây trước, *When* gọi resend, *Then* trả `OTP_RESEND_TOO_SOON` với `retry_after_s=15`.
- *Given* đã qua 60 giây, *When* gửi lại qua Zalo, *Then* mã cũ bị từ chối, mã mới hợp lệ thêm 5 phút, `attempts` giữ nguyên.
- *Given* challenge đã gửi lại 3 lần, *When* gửi lại lần thứ 4, *Then* trả `OTP_RATE_LIMITED`.

**UC-01-04**
- *Given* người dùng mới, *When* chọn "Khá" và bấm Tiếp tục, *Then* `player_profiles.self_assessed_rating=1350`, `player_ratings.rating=1350`, `provisional_left=5` cho mùa hiện tại, màn hiện "Vàng III".
- *Given* đăng nhập bằng SĐT và chưa có họ tên, *When* bấm Tiếp tục mà để trống "Họ và tên", *Then* trả `VALIDATION_ERROR` field `full_name` và không đặt `onboarded_at`.
- *Given* người dùng chưa onboarded, *When* gọi `POST /sessions/{id}/registrations`, *Then* trả `ONBOARDING_REQUIRED`.

**UC-01-05**
- *Given* đang ở bước 3, *When* nhập đủ `Q7SMSH`, *Then* app tự mở `/c/Q7SMSH` (trang CLB Smashers Q7, chế độ Duyệt).
- *Given* trước khi đăng nhập người dùng mở link `https://smashclub.app/s/8QXK2M`, *When* hoàn tất bước 2, *Then* app mở `session-join` của mã `8QXK2M` và không hiện bước 3.
- *Given* bước 3, *When* bấm "Để sau, xem Trang chủ trước", *Then* app tới `/home` và ghi `club_choice='skip'`.

**UC-01-06**
- *Given* access token hết hạn và 3 request bay cùng lúc, *When* refresh, *Then* chỉ có 1 `POST /auth/refresh` và cả 3 request được phát lại thành công.
- *Given* RT1 đã được xoay thành RT2 từ 2 phút trước, *When* gửi RT1, *Then* trả `REFRESH_TOKEN_REUSED`, phiên bị thu hồi và user nhận `security_token_reuse`.
- *Given* đăng nhập trên iPhone và Android, *When* bấm "Đăng xuất mọi thiết bị" trên iPhone, *Then* request kế tiếp từ Android (access token còn hạn) trả `SESSION_REVOKED`, và Android không còn nhận push.
- *Given* đăng xuất, *When* có thông báo `session_reminder` mới, *Then* không gửi push tới thiết bị đó.

**UC-01-07 (P1)**
- *Given* tài khoản chỉ còn danh tính SĐT, *When* gỡ SĐT, *Then* trả `LAST_IDENTITY`.
- *Given* Google `sub` đã thuộc tài khoản khác có CLB, *When* liên kết, *Then* trả `IDENTITY_IN_USE`.

## 11. Câu hỏi mở
1. **Họ tên ở bước 2:** prototype `profile-setup` không có trường "Họ và tên", trong khi đăng nhập bằng SĐT không có tên. Đề xuất thêm trường khi thiếu (BR-01-16). PO xác nhận?
2. **Mức mặc định khi "Bỏ qua":** prototype chọn sẵn "Khá 1.350". Đặc tả đề xuất không chọn sẵn và dùng 1.200 khi bỏ qua. Chốt mức nào?
3. **Social login có bắt buộc thêm SĐT không?** Bắt buộc giúp hợp nhất và step-up OTP, nhưng có thể vướng App Store 5.1.1 (không đòi dữ liệu không cần thiết). Đề xuất: tuỳ chọn, chỉ bắt buộc khi nhận vai trò Chủ nhiệm/Thủ quỹ (BR-01-28).
4. **"Đăng xuất mọi thiết bị" (P0)** chưa có trên `profile/settings.html` (chỉ có "Đăng xuất"). Cần thêm dòng "Thiết bị đang đăng nhập" trong mục Tài khoản.
5. **Màn liên kết phương thức đăng nhập** (UC-01-07) chưa có trong prototype và IA. Đề xuất route `/me/settings/sign-in-methods`.
6. ~~Có hiện nút Apple trên Android?~~ Đã chốt 23/11/2026: bỏ Apple trên mọi nền tảng.
7. Kênh Zalo ZNS cần template OTP được duyệt và chi phí riêng: dùng nhà cung cấp nào, có làm kênh mặc định khi SMS lỗi tự động không?
8. Độ tuổi tối thiểu (Nghị định 13: trẻ em dưới 16 tuổi cần đồng ý của cha mẹ): app có giới hạn ≥ 16 tuổi khi đăng ký không? Xem F02 §11.
