# Thiết lập gửi email OTP (Gmail SMTP để test; Resend + Brevo khi phát hành)

> Dành cho người vận hành. Bối cảnh nghiệp vụ: [F01 UC-01-08](../spec/features/F01-auth-onboarding.md) (BR-01-31 … BR-01-37). Biến môi trường: [ARCHITECTURE §9](ARCHITECTURE.md#9-cấu-hình-biến-môi-trường-chính).
> Mã nguồn: `app/integrations/email.py` (Resend, Brevo, console), `app/services/identity/email_delivery.py` (gửi nền, chuyển nhà cung cấp), `app/services/identity/email_webhooks.py` (bounce / complaint).

Đăng nhập bằng email + OTP **không cần** gì ngoài một tên miền và hai tài khoản miễn phí. Khi chạy dev, không cần làm bước nào ở đây: xem mục 7 (console sender).

## 0. Chưa có tên miền: gửi qua Gmail SMTP (để test, beta nhỏ)
Không cần tên miền: backend đăng nhập SMTP bằng chính tài khoản Gmail và gửi mã từ địa chỉ đó. Giới hạn của Gmail khoảng **500 email/ngày**. Thư đến từ một địa chỉ `@gmail.com` cá nhân nên **không phù hợp khi phát hành thật** (dễ vào Spam khi gửi nhiều, người dùng thấy email cá nhân). Khi phát hành thì chuyển sang mục 1–6.

1. **Tạo (hoặc dùng) một Gmail riêng cho app**, ví dụ `smashclub.app.test@gmail.com`. Không nên dùng Gmail cá nhân chính.
2. **Bật Xác minh 2 bước:** https://myaccount.google.com/security → "Xác minh 2 bước" → bật. App Password chỉ có khi đã bật bước này.
3. **Tạo App Password:** https://myaccount.google.com/apppasswords → đặt tên "SmashClub backend" → Google hiện mật khẩu 16 ký tự (dạng `abcd efgh ijkl mnop`). Chép lại ngay, Google chỉ hiện một lần. Đây **không phải** mật khẩu Gmail; thu hồi được bất cứ lúc nào ở cùng trang.
   - Tài khoản Google Workspace của công ty có thể bị quản trị viên tắt App Password.
4. **Thêm vào `badmintonhub-be/.env`** (không commit):
   ```
   EMAIL_SENDER=real
   EMAIL_PROVIDER_ORDER=smtp
   SMTP_USERNAME=smashclub.app.test@gmail.com
   SMTP_PASSWORD=abcdefghijklmnop
   EMAIL_FROM=SmashClub <smashclub.app.test@gmail.com>
   EMAIL_DAILY_QUOTA=500
   ```
   - Mặc định `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=465`, `SMTP_SECURITY=ssl`. Dùng cổng 587 thì đặt `SMTP_PORT=587` và `SMTP_SECURITY=starttls`.
   - `EMAIL_DAILY_QUOTA=500` để chặn trước khi Gmail khoá: backend dừng ở 80% (400 mail/ngày), bắt CAPTCHA từ 50%.
   - Gmail luôn gửi với địa chỉ của tài khoản, nên phần địa chỉ trong `EMAIL_FROM` phải trùng `SMTP_USERNAME` (tên hiển thị "SmashClub" thì tuỳ ý).
   - Muốn có dự phòng: `EMAIL_PROVIDER_ORDER=smtp,resend` cùng `RESEND_API_KEY` (Resend chế độ thử chỉ gửi được tới email đăng ký Resend).
5. **Khởi động lại:** `docker compose up -d api worker` (trong `badmintonhub-be/`). Đăng nhập bằng email trên app → mail tới hộp thư sau vài giây; tiêu đề có sẵn mã (`482916 là mã đăng nhập SmashClub`).
6. **Kiểm tra khi không nhận được:**
   - `docker compose logs worker | grep email_` : `email_otp_sent provider=smtp` là đã gửi; `email_smtp_auth_failed` là sai App Password / chưa bật 2 bước; `email_provider_retryable status=550` kèm 5.4.5 là đã hết hạn mức ngày của Gmail.
   - Xem mục Spam / Quảng cáo của người nhận.

## 1. Mua tên miền
1. Mua một tên miền riêng cho app, ví dụ `smashclub.app` (Cloudflare Registrar, Namecheap, Porkbun, hoặc nhà đăng ký `.vn`). Nên dùng nơi quản lý DNS cho phép thêm bản ghi TXT, CNAME, MX (Cloudflare DNS miễn phí và nhanh).
2. **Không** gửi từ Gmail / Outlook cá nhân: nhà cung cấp email sẽ từ chối hoặc cho vào thư rác.

## 2. Subdomain gửi riêng
Gửi từ `no-reply@mail.smashclub.app`, không gửi từ tên miền chính. Nếu OTP bị báo spam thì chỉ uy tín của `mail.smashclub.app` bị ảnh hưởng, email công việc ở `smashclub.app` vẫn an toàn.

```
EMAIL_FROM="SmashClub <no-reply@mail.smashclub.app>"
```

Hộp `no-reply@…` không cần tồn tại. Nội dung email không có link (BR-01-37), chỉ có mã.

## 3. Bản ghi DNS (SPF, DKIM, DMARC)
Cả ba bản ghi đều bắt buộc. Thiếu một bản ghi thì Gmail / Yahoo (từ 2024) đưa thư vào spam hoặc từ chối. **Giá trị chính xác lấy từ dashboard của từng nhà cung cấp**; bảng dưới là dạng mẫu.

### 3.1 Resend (nhà cung cấp chính)
Dashboard Resend → **Domains → Add domain** → nhập `mail.smashclub.app`, chọn region (gần Việt Nam nhất: `ap-northeast-1` Tokyo). Resend hiện các bản ghi cần thêm:

| Loại | Tên (host) | Giá trị | Ghi chú |
|---|---|---|---|
| MX | `send.mail.smashclub.app` | `feedback-smtp.ap-northeast-1.amazonses.com` (ưu tiên 10) | Return-path, nhận bounce |
| TXT | `send.mail.smashclub.app` | `v=spf1 include:amazonses.com ~all` | SPF của Resend (nằm ở subdomain `send.`) |
| TXT | `resend._domainkey.mail.smashclub.app` | `p=MIGfMA0GCSqGSIb3…` (khoá công khai dài) | DKIM |

Bấm **Verify**; trạng thái chuyển `Verified` sau vài phút (tối đa 72 giờ nếu DNS chậm).

### 3.2 Brevo (dự phòng)
Brevo → **Senders, Domains & Dedicated IPs → Domains → Add a domain** → `mail.smashclub.app` → chọn "Authenticate the domain yourself". Brevo hiện:

| Loại | Tên (host) | Giá trị | Ghi chú |
|---|---|---|---|
| TXT | `mail.smashclub.app` | `brevo-code:xxxxxxxxxxxxxxxx` | Xác minh quyền sở hữu |
| CNAME | `brevo1._domainkey.mail.smashclub.app` | `b1.mail-smashclub-app.dkim.brevo.com` | DKIM 1 |
| CNAME | `brevo2._domainkey.mail.smashclub.app` | `b2.mail-smashclub-app.dkim.brevo.com` | DKIM 2 |
| TXT | `mail.smashclub.app` | `v=spf1 include:spf.brevo.com ~all` | SPF của Brevo |

Mỗi tên host chỉ được có **một** bản ghi SPF. Resend đặt SPF ở `send.mail.smashclub.app`, Brevo ở `mail.smashclub.app`, nên hai bản ghi không đụng nhau. Nếu sau này thêm dịch vụ khác gửi từ `mail.smashclub.app` thì gộp vào cùng một dòng: `v=spf1 include:spf.brevo.com include:… ~all`.

Thêm địa chỉ gửi `no-reply@mail.smashclub.app` ở **Senders** của Brevo (tên hiển thị `SmashClub`).

Cloudflare: các bản ghi CNAME của DKIM phải để **DNS only** (mây xám), không bật proxy.

### 3.3 DMARC (một bản ghi cho subdomain gửi)
| Loại | Tên (host) | Giá trị |
|---|---|---|
| TXT | `_dmarc.mail.smashclub.app` | `v=DMARC1; p=quarantine; rua=mailto:dmarc@smashclub.app; adkim=r; aspf=r; pct=100` |

- `p=quarantine`: thư không qua SPF/DKIM bị đưa vào spam (đúng đặc tả). Chạy ổn vài tuần thì có thể nâng lên `p=reject`.
- `rua`: nơi nhận báo cáo tổng hợp hằng ngày. Dùng một hộp thư thật, hoặc dịch vụ đọc báo cáo miễn phí (Cloudflare DMARC Management, Postmark DMARC).

Kiểm tra: gửi thử một mã tới Gmail → mở thư → "Hiển thị bản gốc" → phải thấy `SPF: PASS`, `DKIM: PASS`, `DMARC: PASS`.

## 4. API key
| Nhà cung cấp | Nơi tạo | Quyền | Biến |
|---|---|---|---|
| Resend | **API Keys → Create API key** | `Sending access`, giới hạn domain `mail.smashclub.app` | `RESEND_API_KEY=re_…` |
| Brevo | **SMTP & API → API keys → Generate** | Mặc định | `BREVO_API_KEY=xkeysib-…` |

Key chỉ đặt trong `.env` của server hoặc secret manager, **không commit**, không gửi qua chat. Đổi key ngay nếu lộ.

Hạn mức miễn phí (11/2026, kiểm tra lại trên trang giá): Resend 100 email/ngày, 3.000/tháng; Brevo 300 email/ngày. Server dừng ở 80 % hạn mức của nhà cung cấp chính (`EMAIL_DAILY_QUOTA=100`, `EMAIL_DAILY_CAP_PCT=80`), cảnh báo ở 70 %, bắt CAPTCHA từ 50 %. Lên gói trả phí thì tăng `EMAIL_DAILY_QUOTA` cho khớp.

## 5. Webhook bounce / complaint
Bounce cứng hoặc bị báo spam → địa chỉ bị chặn gửi 30 ngày (`EMAIL_UNDELIVERABLE`). Giữ tỉ lệ bounce thấp là điều kiện để không bị nhà cung cấp khoá tài khoản.

### Resend
Dashboard → **Webhooks → Add endpoint**
- URL: `https://api.smashclub.app/api/v1/webhooks/email/resend`
- Sự kiện: `email.bounced`, `email.complained` (có thể bật thêm `email.delivered`, server bỏ qua).
- Sau khi tạo, copy **Signing secret** (dạng `whsec_…`) → `RESEND_WEBHOOK_SECRET`. Server kiểm chữ ký Svix (`svix-id`, `svix-timestamp`, `svix-signature`, lệch giờ tối đa 5 phút).

### Brevo
Brevo không ký webhook, nên URL mang một token bí mật:
1. Sinh token: `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` → `BREVO_WEBHOOK_TOKEN`.
2. Brevo → **Transactional → Settings → Webhook → Add a new webhook**
   - URL: `https://api.smashclub.app/api/v1/webhooks/email/brevo?token=<BREVO_WEBHOOK_TOKEN>`
   - Sự kiện: `Hard bounce`, `Spam`, `Invalid email`, `Blocked`.

Chưa đặt secret / token thì endpoint luôn trả `401 WEBHOOK_SIGNATURE_INVALID` (đóng mặc định).

## 6. Biến môi trường cần đặt ở staging / production
```env
LOGIN_METHODS=email,password,google,facebook   # thêm ",phone" khi bật lại SMS
EMAIL_SENDER=real
EMAIL_PROVIDER_ORDER=resend,brevo
EMAIL_FROM="SmashClub <no-reply@mail.smashclub.app>"
RESEND_API_KEY=re_...
BREVO_API_KEY=xkeysib-...
RESEND_WEBHOOK_SECRET=whsec_...
BREVO_WEBHOOK_TOKEN=...
EMAIL_DISPATCH=arq                       # cần chạy worker: uv run arq app.workers.WorkerSettings
EMAIL_DAILY_QUOTA=100
OTP_PEPPER=<chuỗi ngẫu nhiên dài>         # bắt buộc ngoài dev
FIELD_ENCRYPTION_KEY=<khoá Fernet>       # mã hoá mã OTP trong job nền
# Chống bot (khuyến nghị):
FIREBASE_PROJECT_NUMBER=123456789012     # Firebase console → Project settings → Project number
APP_CHECK_REQUIRED=false                 # bật true khi mọi bản app đã gửi App Check
TURNSTILE_SECRET=0x4AAAAAAA...           # Cloudflare → Turnstile → site → Secret key
# App Review (chỉ bật khi đang nộp duyệt):
REVIEW_MODE=false
REVIEW_EMAIL=review@smashclub.app
REVIEW_CODE=246810
```
Danh sách đầy đủ và mặc định: ARCHITECTURE §9. Tạo `FIELD_ENCRYPTION_KEY`: `python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`.

Danh sách tên miền email tạm thời ở `badmintonhub-be/app/data/disposable_domains.txt`. Cập nhật hằng tuần từ <https://github.com/disposable-email-domains/disposable-email-domains> (file `disposable_email_blocklist.conf`), giữ một tên miền mỗi dòng.

## 7. Thử ở máy dev (console sender)
Mặc định `EMAIL_SENDER=console`: không gửi email thật, chỉ ghi log email đã che (`ki•••@gmail.com`).

```env
ENVIRONMENT=development
EMAIL_SENDER=console
EMAIL_DISPATCH=inline     # gửi ngay trong request, không cần worker
OTP_DEBUG_ECHO=true       # chỉ có tác dụng ở development/test
EMAIL_MX_CHECK=false      # khi máy không có mạng
```

1. `uv run uvicorn app.main:app --reload --port 8010`
2. Xin mã:
   ```bash
   curl -s localhost:8010/api/v1/auth/otp/request -H 'content-type: application/json' \
     -d '{"email":"kiet@gmail.com","purpose":"login"}'
   ```
   Phản hồi có `debug_code` (vì `OTP_DEBUG_ECHO=true`) và log API in dòng `[DEV EMAIL] to kiet@gmail.com: 482916 là mã đăng nhập SmashClub`. Tắt `OTP_DEBUG_ECHO` thì mã không xuất hiện ở đâu cả.
3. Xác minh:
   ```bash
   curl -s localhost:8010/api/v1/auth/otp/verify -H 'content-type: application/json' \
     -d '{"challenge_id":"<id>","code":"482916"}'
   ```
4. Trạng thái gửi: `curl -s localhost:8010/api/v1/auth/otp/<id>/status` → `queued` / `sent` / `delivery_failed`.

Muốn thử gửi thật từ máy dev: đặt `EMAIL_SENDER=real` + `RESEND_API_KEY` của một domain đã verify, gửi tới email của chính mình. Có thể dùng địa chỉ thử của Resend `delivered@resend.dev` (không tốn uy tín domain) hoặc `bounced@resend.dev` để thử webhook bounce.

## 8. Giám sát
Không có hệ thống cảnh báo riêng; server ghi log có cấu trúc (JSON ở staging/prod) để đặt alert trên nền tảng log:

| Sự kiện log | Khi nào |
|---|---|
| `email_quota_warning` | Đã dùng ≥ 70 % hạn mức ngày |
| `email_quota_exhausted` | Chạm trần 80 %, ngừng gửi tới 00:00 UTC (UC-01-08 E2) |
| `email_failure_rate_warning` | > 5 % lần gửi lỗi trong cửa sổ 15 phút (tối thiểu 20 lần) |
| `email_bounce_rate_warning` | Bounce > 2 % số email gửi trong ngày (tối thiểu 50) |
| `email_otp_sent` / `email_otp_failed` / `email_otp_retryable` | Mỗi lần gửi: nhà cung cấp, `message_id`, thời gian, email đã che |
| `email_suppressed`, `email_locked` | Địa chỉ bị chặn gửi / bị khoá 30 phút |

Bộ đếm trong Redis: `email:quota:<YYYYMMDD>` (số mã đã phát trong ngày), `email:stats:<YYYYMMDD>:{sent,failed,bounced}`. Log không bao giờ chứa mã OTP hay email đầy đủ.
