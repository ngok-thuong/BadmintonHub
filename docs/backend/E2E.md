# Test end-to-end (auth)

Chạy trên **stack thật**: Postgres + Redis (Docker), API (uvicorn) và worker ARQ chạy thật, email gửi bằng console sender (mã OTP trả về trong `debug_code`). Hai bộ test:

| Bộ | Vị trí | Kiểm |
|---|---|---|
| Backend HTTP | `badmintonhub-be/e2e/test_auth_e2e.py` (17 test) | Email OTP (đăng ký, onboarding, đăng nhập lại), chuẩn hoá email / không gộp alias, không lộ tài khoản, nhập sai 5 lần, mã dùng 1 lần, gửi lại 60 giây, mã mới huỷ mã cũ, hạn mức theo email, email sai / dùng một lần, SĐT tắt, Apple / mật khẩu đã bỏ, Google / Facebook chưa cấu hình trả lỗi rõ, xoay vòng refresh + phát hiện dùng lại, đăng xuất / đăng xuất mọi nơi, step-up qua email, gỡ phương thức cuối, xoá tài khoản, webhook bounce chặn gửi, worker gửi mail (`queued → sent`) |
| App (Flutter) | `badmintonhub-fe/mobile/test_e2e/auth_live_test.dart` (6 test) | Code thật của app (AuthController → AuthApi → Dio + interceptor → SessionManager) gọi API thật: đăng ký email OTP, khôi phục phiên khi mở lại app, đăng xuất; sai mã; phiên bị thu hồi thì app tự đăng xuất; **sinh trắc học** (bật → mở app bị khoá → mở khoá gọi `/auth/refresh` thật → máy khác "đăng xuất mọi thiết bị" → mở khoá bị từ chối, két bị xoá); xoá tài khoản qua step-up email. Chỉ cảm biến sinh trắc học là giả lập |

Hai bộ này **không** chạy trong `uv run pytest` / `flutter test` thường ngày (nằm ngoài `tests/`, `test/`).

## Cách chạy
```bash
cd badmintonhub-be
# 1. Postgres + Redis riêng cho E2E (cổng khác dev để không đụng DB dev)
PG_PORT=5496 REDIS_PORT=6396 docker compose -p bh-e2e up -d postgres redis

# 2. Biến môi trường
export ENVIRONMENT=development OTP_DEBUG_ECHO=true EMAIL_SENDER=console EMAIL_DISPATCH=arq
export DATABASE_URL=postgresql+asyncpg://badminton:badminton@localhost:5496/badmintonhub
export REDIS_URL=redis://localhost:6396/0
export JWT_SECRET=e2e-jwt-secret-0123456789abcdef0123456789abcdef OTP_PEPPER=e2e-pepper
export LOGIN_METHODS=email,password,google,facebook EMAIL_MX_CHECK=false BREVO_WEBHOOK_TOKEN=e2e-brevo-token
# Mọi test chạy từ 1 IP: nới hạn mức theo IP / thiết bị / CAPTCHA (hạn mức theo email giữ nguyên)
export EMAIL_OTP_PER_IP_HOUR=1000 EMAIL_OTP_PER_DEVICE_HOUR=1000 EMAIL_DAILY_QUOTA=100000 EMAIL_CAPTCHA_IP_DISTINCT=1000

# 3. Migrate, chạy API và worker (2 terminal)
uv run alembic upgrade head
uv run uvicorn app.main:app --host 127.0.0.1 --port 8096
uv run arq app.workers.WorkerSettings

# 4. Test
E2E_BASE_URL=http://127.0.0.1:8096 uv run pytest e2e -q -p no:cacheprovider --rootdir=e2e -c /dev/null
cd ../badmintonhub-fe/mobile
flutter test test_e2e --dart-define=API_BASE_URL=http://127.0.0.1:8096/api/v1

# 5. Dọn
PG_PORT=5496 REDIS_PORT=6396 docker compose -p bh-e2e down -v
```
Bộ backend mất khoảng 2 phút (có 1 test chờ 31 giây cho cửa sổ refresh và 1 test chờ 61 giây cho thời gian gửi lại).

## Chưa phủ (cần thiết bị / tài khoản thật)
- Google, Facebook đăng nhập thật (cần App ID, client ID, máy thật): xem `badmintonhub-fe/mobile/docs/AUTH-SETUP.md`.
- Gửi email thật qua Resend / Brevo, SPF/DKIM/DMARC: xem `docs/backend/EMAIL-SETUP.md`.
- Cảm biến sinh trắc học thật trên Android / iOS: xem `badmintonhub-fe/mobile/docs/BIOMETRIC-TEST-CHECKLIST.md`.
- App Check, Turnstile thật.

## Walk-through MVP trên app (J0 → J1 → J4 → J5 → J10)
Ngoài hai bộ test auth ở trên còn bộ script Playwright điều khiển bản web của app trên stack thật (DB `bh_mvp`, Redis db 3, API :8110, web :8192): `badmintonhub-fe/mobile/tool/e2e_mvp/`. Cách chạy, kết quả từng luồng, ảnh chụp và danh sách lỗi: [MVP_WALKTHROUGH.md](MVP_WALKTHROUGH.md).

Biến môi trường của harness (cập nhật 01/12/2026, gộp bản vá của audit `docs/qa-2026-12-01/harness/`):
- `E2E_DB`, `E2E_REDIS_DB`, `E2E_API_PORT`, `E2E_WEB_PORT`: chạy stack thứ hai cạnh stack walk-through (ví dụ stack QA `bh_qa` / 9 / 8130 / 8194).
- `E2E_HOST`: host mà bản web được build để gọi (`build.sh`) và Playwright mở (`lib.mjs`). Khác `127.0.0.1` thì Chrome được bật cờ coi origin http đó là secure context (WebCrypto của `flutter_secure_storage`). `E2E_BIND=0.0.0.0` cho `spa_server.py` mở ra LAN.
- `E2E_OUT`: thư mục gốc chứa ảnh (mặc định `badmintonhub-fe/mobile/e2e-artifacts/`). Khổ chụp 390×844.
- Script: `j0` (vào CLB bằng mã `TDCLUB` ở onboarding bước 3), `j0s` (người mới **không có mã**: gợi ý `GET /clubs/suggestions` → `/discover/clubs/:id` → xin vào → Tìm CLB `GET /clubs/search`), `j1`, `j4`, `j5` (nhật ký hiện "Đã duyệt"), `j10`; `roles.mjs <user>` duyệt mọi màn CLB theo từng vai trò và trả mã 1 nếu có 403; `tour.mjs`, `create.mjs`.
