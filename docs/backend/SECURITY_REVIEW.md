# Rà soát bảo mật theo OWASP API Security Top 10 (2023)

Ngày rà soát: 25/11/2026, nhánh `sprint6-ops-security`. Phạm vi: backend `badmintonhub-be/` (157 operation REST dưới `/api/v1`, WebSocket `/api/v1/ws`, `/metrics`, `/health`).

**Cách làm và giới hạn.** Đọc tầng lõi (`app/core/*`), toàn bộ luồng xác thực, hai webhook, WebSocket, cấu hình triển khai, liệt kê các operation không cần đăng nhập từ OpenAPI, và soát theo từng mục của Top 10. Phân quyền theo đối tượng dựa vào ma trận test `tests/test_security_bola.py` chứ **không** đọc từng dòng của cả 157 operation. Chưa làm: pentest động, quét phụ thuộc (SCA), soát app Flutter, soát hạ tầng thật (chưa có staging). Đường dẫn dưới đây tính từ `badmintonhub-be/`.

Trạng thái: **Đạt** (không thấy vấn đề), **Đã sửa** (sửa trong đợt này, có test), **Còn mở** (xem §3).

## 1. Tóm tắt

| # | Hạng mục | Trạng thái | Rủi ro còn lại |
|---|---|---|---|
| API1 | Broken Object Level Authorization | Đã sửa 1 điểm (F-9), có ma trận test | Thấp |
| API2 | Broken Authentication | Đã sửa 2 điểm (thêm O-8) | Thấp |
| API3 | Broken Object Property Level Authorization | Đạt (soát mẫu) | Thấp |
| API4 | Unrestricted Resource Consumption | Đã sửa 5 điểm, còn mở 1 | Thấp |
| API5 | Broken Function Level Authorization | Đạt, có ma trận test theo vai | Thấp |
| API6 | Unrestricted Access to Sensitive Business Flows | Đạt một phần, còn mở 1 | Thấp đến trung bình |
| API7 | Server Side Request Forgery | Đạt | Thấp |
| API8 | Security Misconfiguration | Đã sửa 5 điểm (thêm F-6, O-6, O-9) | Thấp |
| API9 | Improper Inventory Management | Đã sửa 1 điểm | Thấp |
| API10 | Unsafe Consumption of APIs | Đạt | Thấp |

## 2. Chi tiết từng hạng mục

### API1: Broken Object Level Authorization. Đã sửa 1 điểm
- **Bằng chứng.** Mọi service lấy ngữ cảnh thành viên rồi mới đọc/ghi: `app/services/rbac/permissions.py:94` (`MemberContext.require`), `:184` (`PermissionService.require`); ví dụ quỹ `app/services/fund/funds.py:147`, đối soát `app/services/fund/reconciliation.py:359`, buổi chơi `app/services/sessions/service.py:629`. Kênh realtime kiểm tra tư cách thành viên trước khi cho đăng ký: `app/services/realtime_access.py:28`. Thông báo và phiên đăng nhập lọc theo `user_id` của token.
- **Test.** `tests/test_security_bola.py:25` (người ngoài đọc 31 đường dẫn của CLB khác, phải nhận 403/404), `:112` (ghi), `:70` (buổi chỉ dành cho thành viên bị ẩn), `:132` (thông báo và phiên chỉ của chủ sở hữu).
- **Ma trận theo vai (O-7, đã đóng 26/11/2026).** `tests/test_security_authz_matrix.py` sinh ca từ F04 §2.2 (`app/core/permissions.py`): 43 thao tác của ban chủ nhiệm trên **đối tượng thật** của CLB A (CLB, quỹ, buổi, trận, phiếu chi, khoản thu, bút toán, yêu cầu gia nhập, mã mời, đăng ký). (a) Chủ nhiệm và thành viên thường của CLB B gọi cả 43: phải 403 `NOT_A_MEMBER`/`PERMISSION_DENIED` hoặc 404 `*_NOT_FOUND`. (b) Thủ quỹ, Ban chuyên môn, Thành viên của CLB A gọi mọi thao tác mà ma trận không cho vai đó (ô ◐ không thoả điều kiện tính là ✗): phải 403 `PERMISSION_DENIED` hoặc mã nghiệp vụ của điều kiện ◐ (`NOT_SCORER`, `GUARANTOR_MUST_BE_CHAIRMAN`), không bao giờ 2xx hay lời nhắc step-up. Test `test_matrix_covers_every_admin_key` bắt buộc mọi khoá không thuộc Thành viên đều có ca, trừ danh sách khoá chưa có route (P1/P2).
- **Đã sửa (F-9): người ghi điểm đã rời CLB vẫn điều khiển được trận.** Ma trận phát hiện bắt đầu trận, ghi điểm, chuyển khoá ghi điểm, mã QR xác nhận và huỷ trận đang mở chỉ so `matches.scorer_id == người gọi`, không kiểm tra tư cách thành viên. Người đã rời, bị mời ra hay bị cấm khỏi CLB nhưng vẫn là `scorer_id` vẫn ghi điểm và huỷ được trận (Elo tính theo kết quả này). Nay các đường đó gọi `require("match.score")` trước (F04: `match.score` ◐ chỉ dành cho thành viên đang hoạt động): `app/services/matches/service.py:548` (`start`), `:585` (`transfer_scorer`), `:624` (`confirm_qr`), `:635` (`void`), `app/services/matches/live.py:59` (`_check_lock`). Người ngoài CLB giờ nhận `NOT_A_MEMBER` thay vì `NOT_SCORER`. Test: `tests/test_security_authz_matrix.py:333`.
- **Rủi ro còn lại: thấp.** Ca có điều kiện ◐ phức tạp (hạn mức duyệt chi của Thủ quỹ, quyền trên buổi do chính Thành viên tạo) vẫn do test của từng tính năng phủ.

### API2: Broken Authentication. Đã sửa 1 điểm
- **Bằng chứng tốt.** Access token HS256 15 phút, bắt buộc `exp`, `sub`, `sid`, `typ=access`, cố định thuật toán: `app/core/security.py:55-64`. Mỗi request kiểm tra phiên còn hiệu lực và tài khoản còn hoạt động; đăng xuất tất cả có hiệu lực ngay qua Redis: `app/core/deps.py:28-49`. Refresh token ngẫu nhiên 48 byte, chỉ lưu SHA-256: `app/core/security.py:67-72`. Mật khẩu Argon2id: `app/services/identity/password.py:18`. Khoá theo email (5 lần sai) và theo IP (30 lần sai) trong 15 phút: `app/services/identity/password.py:160`, `:165`. OTP giới hạn theo số điện thoại/email, IP, thiết bị: `app/services/identity/otp.py:185-205`. Mã OTP chỉ được trả về trong response khi `OTP_DEBUG_ECHO` **và** môi trường dev/test: `app/services/identity/otp.py:274`. Tài khoản demo cho App Review cần bật cả `REVIEW_MODE`, địa chỉ và mã: `app/services/identity/otp.py:157`. Log che `token`, `password`, `otp`…: `app/core/logging.py:20`.
- **Đã sửa (F-1).** Trước đây staging/production chấp nhận mọi `JWT_SECRET` khác chuỗi mẫu, kể cả chuỗi vài ký tự: khoá HS256 đoán được nghĩa là ai cũng tự ký được access token. Nay ngoài dev/test, khoá ngắn hơn 32 ký tự bị từ chối (`SERVER_MISCONFIGURED`): `app/core/security.py:29`. Test: `tests/test_security_hardening.py:72`.
- **Rủi ro còn lại: thấp.** Xoay khoá ký đã có (`kid` + danh sách khoá cũ, O-8 đã đóng ở §5).

### API3: Broken Object Property Level Authorization. Đạt (soát mẫu)
- **Bằng chứng.** Đầu vào là schema Pydantic khai báo tường minh; các chỗ gán hàng loạt đều lặp trên trường đã qua schema: `app/services/clubs/service.py:316-322`, `app/services/sessions/service.py:769-771`, `app/services/fund/funds.py:405-409`, `app/services/identity/devices.py:61-64` (danh sách trường cố định). Đầu ra dùng `response_model` riêng: trang công khai của CLB không có danh sách thành viên, số điện thoại hay sổ quỹ (`app/schemas/club.py:188`); số điện thoại thành viên chỉ trả khi người đó bật hiển thị (`app/schemas/club.py:369`); số tài khoản ngân hàng lưu mã hoá và chỉ trả dạng che.
- **Rủi ro còn lại: thấp.** Chỉ soát mẫu các schema chính (CLB, thành viên, quỹ), chưa soát hết mọi schema đầu ra.

### API4: Unrestricted Resource Consumption. Đã sửa 5 điểm, còn mở 1
- **Bằng chứng tốt.** Phân trang con trỏ có trần 100: `app/core/pagination.py:24`. Lô sự kiện chấm điểm tối đa 200: `app/schemas/match.py:215`; đọc sự kiện tối đa 1 000: `app/api/v1/endpoints/matches.py:163`. Danh sách buổi chơi bị chặn theo khoảng ngày (`date_window`): `app/services/sessions/service.py:631`. Tra mã mời giới hạn theo IP và người dùng: `app/services/invites/service.py:64-65`. Hạn mức email OTP theo giờ/ngày và trần 80 % quota nhà cung cấp: `app/core/config.py` (nhóm `email_*`). WebSocket đóng nếu không xác thực trong 10 giây hoặc im lặng 60 giây: `app/api/v1/endpoints/ws.py:23-24`.
- **Đã sửa (F-2): không có giới hạn kích thước body.** Hai webhook không cần đăng nhập đọc toàn bộ body vào bộ nhớ (`app/api/v1/endpoints/webhooks_email.py:27`, `app/api/v1/endpoints/fund_payments.py:112`), nên ai cũng gửi được body hàng trăm MB. Nay mọi body lớn hơn `MAX_BODY_BYTES` (mặc định 1 MiB; không endpoint nào nhận upload) bị trả 413 `PAYLOAD_TOO_LARGE` trước khi đệm, kể cả body gửi kiểu chunked: `app/core/hardening.py:23`, gắn ở `app/main.py:54`. Test: `tests/test_security_hardening.py:21`, `:33`.
- **Đã sửa (F-3): một socket đăng ký được vô hạn kênh.** Mỗi lệnh `sub` tốn 1 đến 3 truy vấn và giữ một mục trong hub. Nay mỗi kết nối tối đa `WS_MAX_CHANNELS` kênh (mặc định 50), vượt thì nhận `TOO_MANY_CHANNELS`: `app/api/v1/endpoints/ws.py:89`. Test: `tests/test_security_hardening.py:83`.
- **Đã sửa (F-6, trước là O-1): IP thật sau reverse proxy.** Trước đây hạn mức theo IP và danh sách IP của webhook ngân hàng dùng `request.client.host`: sau proxy mọi người dùng chung IP của proxy (30 lần đăng nhập sai khoá đăng nhập của tất cả, danh sách IP webhook vô tác dụng), còn nếu tin mọi `X-Forwarded-For` thì ai cũng giả được IP. Nay một hàm duy nhất `client_ip` chỉ đọc `X-Forwarded-For` khi peer trực tiếp thuộc `TRUSTED_PROXIES` (IP/CIDR, mặc định rỗng = không tin ai) và lấy hop không tin cậy ngoài cùng bên phải: `app/core/client_ip.py:41`, `:62`; dùng cho mọi quyết định theo IP qua `client_meta` (`app/core/deps.py:80`: hạn mức OTP, đăng nhập mật khẩu, mã mời, audit) và webhook ngân hàng (`app/api/v1/endpoints/fund_payments.py:116`). Test: `tests/test_request_limits.py:59` (bảng 11 trường hợp: peer không tin cậy, hop giả chèn bên trái, nhiều proxy, nhiều header, rác, IPv4-mapped), `:71` (danh sách IP webhook), `:88` (khoá IP đăng nhập tính theo từng client thật sau proxy).
- **Đã sửa (F-7, trước là O-2): rate limit chung.** Mọi route `/api/v1` đi qua dependency cấp router `global_rate_limit`: theo `user_id` khi có access token hợp lệ (kiểm chữ ký và hạn, không đọc DB), ngược lại theo IP thật (F-6); cửa sổ cố định 1 phút, 1 lượt gọi Redis (`INCR` + `EXPIRE` gộp pipeline) mỗi request. Vượt ngưỡng trả envelope chuẩn `RATE_LIMITED` (429) kèm `Retry-After` và `details.retry_after_s`: `app/core/throttle.py:60`, `app/core/redis.py:79`, gắn ở `app/api/v1/router.py:27`. Ngưỡng mặc định `RATE_LIMIT_USER_PER_MINUTE=600`, `RATE_LIMIT_IP_PER_MINUTE=3000` (`0` = tắt): gấp khoảng 2 lần mức một người dùng trong kịch bản k6 nặng nhất (`fund_topup`, khoảng 285 request/phút mỗi VU) và gấp khoảng 3 lần lưu lượng chưa đăng nhập từ một IP trong kịch bản `auth`, nên không chặn load test và bộ test (Redis giả tạo mới mỗi test). Các hạn mức riêng (OTP, đăng nhập, mã mời, nhắc nợ, nạp quỹ) vẫn áp dụng thêm. Test: `tests/test_request_limits.py:106` (envelope, header, người khác không bị ảnh hưởng, cửa sổ mới), `:129` (theo IP, token sai, `X-Forwarded-For` giả, route ngoài `/api/v1`), `:147` (tắt), `:153` (ngưỡng mặc định). OpenAPI không đổi.
- **Đã sửa (F-8, trước là O-3): giới hạn WebSocket.** Tối đa `WS_MAX_CONNECTIONS_PER_USER` (10) socket mỗi người dùng trên **mọi instance** (sorted set Redis `ws:conns:<user_id>`, mục của instance chết tự hết hạn sau 180 giây), vượt thì `TOO_MANY_CONNECTIONS` và đóng **4429**: `app/core/ws_guard.py:41`, `app/api/v1/endpoints/ws.py:97`. Khung lớn hơn `WS_MAX_FRAME_BYTES` (64 KiB) bị từ chối trước khi parse JSON, kể cả trước khung `auth`, đóng **1009**: `app/core/ws_guard.py:96`, `app/api/v1/endpoints/ws.py:80`, `:117`; triển khai chạy uvicorn với `--ws-max-size 65536` (ARCHITECTURE §12) để khung lớn bị chặn ngay ở tầng giao thức. Quá `WS_MAX_FRAMES_PER_MINUTE` (120) khung client mỗi phút trên một socket thì `RATE_LIMITED` và đóng **4429**: `app/core/ws_guard.py:79`, `app/api/v1/endpoints/ws.py:124`. Test: `tests/test_request_limits.py:167`, `:206`, `:227`, `:245`, `:252`.
- **Còn mở:** O-4 (một số danh sách chưa phân trang).
- **Rủi ro còn lại: thấp.** Ngưỡng F-7 là ước lượng cho MVP, cần chỉnh lại theo số liệu thật ở staging; chưa có hạn mức theo luồng nghiệp vụ (O-5).

### API5: Broken Function Level Authorization. Đạt
- **Bằng chứng.** Ma trận quyền theo vai (F04 §2.2) nằm một chỗ: `app/core/permissions.py:124` (`role_permissions`); service gọi `require("<quyền>")`, ví dụ `fund.topup` (`app/services/fund/topup.py:137`), `fund.payment.confirm` (`app/services/fund/reconciliation.py:359`), `fund.charge.remind` (`app/services/fund/debts.py:191`). Thao tác tiền nhạy cảm cần step-up OTP: `app/services/rbac/step_up.py:65`, dùng ở `app/services/fund/corrections.py:81`. Không có route quản trị riêng. `/metrics` cần Bearer token, và trả 404 ở staging/production nếu chưa cấu hình token: `app/core/metrics.py:89-95`.
- **Test.** `tests/test_security_bola.py:112` (người ngoài gọi các thao tác ghi), `tests/test_security_authz_matrix.py` (thành viên CLB khác, Thủ quỹ / Ban chuyên môn / Thành viên gọi chức năng của vai khác, sinh từ F04 §2.2), `tests/test_roles_access.py`, `tests/test_metrics.py`.
- **Cache quyền.** `PermissionService` đọc ngữ cảnh thành viên qua cache Redis TTL 30 giây (`app/core/permission_cache.py`); thu hồi vai trò, rời/bị mời ra/bị cấm, đổi `standing` có hiệu lực ngay request kế tiếp vì token bị thay trước và sau COMMIT trong chính request đó. Redis lỗi thì đọc DB. Giới hạn: SQL thô (`text()`) sửa `club_members`/`club_member_roles` không được phát hiện, phải gọi `invalidate_member`/`invalidate_club`; nếu Redis lỗi đúng lúc thay token sau COMMIT thì entry cũ sống tối đa hết TTL. Test: `tests/test_permission_cache.py`.
- **Rủi ro còn lại: thấp.** Đã sửa F-9 (xem API1).

### API6: Unrestricted Access to Sensitive Business Flows. Đạt một phần
- **Bằng chứng.** Gửi OTP có hạn mức, CAPTCHA (Turnstile) khi nghi ngờ và App Check tuỳ chọn: `app/services/identity/otp.py:185-205`, `app/core/config.py` (`email_captcha_*`, `app_check_required`). Nhắc nợ có giới hạn tần suất: `app/services/fund/debts.py:201`. Tạo payment intent có giới hạn (429): `app/services/fund/topup.py:203`. Các thao tác ghi tiền dùng `Idempotency-Key`: `app/core/idempotency.py:36`. Webhook ngân hàng cần chữ ký HMAC theo từng quỹ, lệch thời gian tối đa 300 giây, danh sách IP tuỳ chọn: `app/services/fund/reconciliation.py:150-184`.
- **Còn mở:** O-5 (chưa có giới hạn cho tạo CLB, xin gia nhập, đăng ký buổi chơi hàng loạt từ một tài khoản).
- **Rủi ro còn lại: thấp đến trung bình.**

### API7: Server Side Request Forgery. Đạt
- **Bằng chứng.** Mọi lời gọi ra ngoài đi tới host cố định, người dùng không điều khiển được URL: Facebook Graph (`app/services/identity/social.py:145`), JWKS của Facebook (`:98`), Google (`:67`), Turnstile (`app/integrations/attestation.py:81`), nhà cung cấp email/SMS/FCM (`app/integrations/email.py:123`, `app/integrations/sms.py:65`, `app/integrations/fcm.py:122`). Ảnh đại diện từ mạng xã hội chỉ lưu URL, server không tải về. Chưa có tính năng nhận URL từ người dùng (webhook do người dùng cấu hình, xem trước liên kết…).
- **Rủi ro còn lại: thấp.** Cần soát lại khi làm media (Sprint 8).

### API8: Security Misconfiguration. Đã sửa 2 điểm, còn mở 3
- **Bằng chứng tốt.** CORS chỉ cho origin trong `CORS_ORIGINS`; regex localhost chỉ bật ở dev/test: `app/main.py:48`. Lỗi không lường trước trả thông báo chung kèm mã truy vết, không lộ stack trace: `app/core/errors.py:69-75`. Khoá mã hoá trường bắt buộc ngoài dev: `app/core/security.py:76-84`. Webhook email từ chối khi chưa cấu hình secret (fail closed): `app/services/identity/email_webhooks.py:47`, `:69`. SQL đi qua SQLAlchemy có tham số, không thấy ghép chuỗi SQL.
- **Đã sửa (F-4): thiếu header bảo mật.** Nay mọi response có `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, và `Strict-Transport-Security` ngoài dev/test: `app/core/hardening.py:89-105`, gắn ở `app/main.py:55`. Test: `tests/test_security_hardening.py:46`.
- **Đã sửa (F-5), xem API9:** tài liệu tương tác bị tắt ở production.
- **Đã sửa (F-6), xem API4:** cấu hình proxy tin cậy `TRUSTED_PROXIES`.
- **Đã đóng ở §5:** O-6 (image chạy bằng root, `uv:latest`) và O-9 (`/health` trả tên môi trường, chưa có readiness).
- **Rủi ro còn lại: trung bình** cho tới khi có cấu hình triển khai thật.

### API9: Improper Inventory Management. Đã sửa 1 điểm
- **Bằng chứng.** Một phiên bản duy nhất `/api/v1` (`app/core/config.py:10`); hợp đồng API được commit (`openapi.json`) và danh mục sinh tự động (`docs/backend/API-CATALOG.md`). Operation công khai (không cần token) chỉ gồm: `/health`, `/api/v1/ping`, nhóm `/auth/*` trước đăng nhập, xem trước mã mời, hai webhook có chữ ký.
- **Đã sửa (F-5).** `/docs`, `/redoc`, `/openapi.json` trước đây mở ở mọi môi trường. Nay tắt khi `ENVIRONMENT=production` (vẫn bật ở dev, test, staging): `app/core/config.py:162`, `app/main.py:38-40`. Test: `tests/test_security_hardening.py:58`.
- **Rủi ro còn lại: thấp.** Script demo (`app/scripts/demo_bank_webhook.py`, `seed_canon.py`) không được nối vào API; cần bảo đảm không chạy trên production.

### API10: Unsafe Consumption of APIs. Đạt
- **Bằng chứng.** Google `id_token` kiểm tra chữ ký, `aud` thuộc danh sách client id, `iss`, nonce: `app/services/identity/social.py:66-77`. Facebook: token phải hợp lệ **và** cấp cho đúng app (`debug_token`), gọi `/me` kèm `appsecret_proof`, đối chiếu `user_id`; Limited Login kiểm tra JWKS, `aud`, `iss`, nonce bắt buộc: `app/services/identity/social.py:114-128`, `:146-167`. Email Facebook không bao giờ dùng để ghép tài khoản. Mọi lời gọi ra ngoài có timeout (5 đến 10 giây): `app/integrations/email.py:120`, `app/integrations/sms.py:57`, `app/integrations/attestation.py:81`, `app/core/config.py` (`fcm_timeout_seconds`). Payload webhook được xác minh chữ ký trước rồi mới validate bằng schema.
- **Rủi ro còn lại: thấp.**

## 3. Việc còn mở

| Mã | Hạng mục | Vấn đề | Rủi ro | Đề xuất |
|---|---|---|---|---|
| O-4 | API4 | Danh sách trả mảng không phân trang: yêu cầu gia nhập (`app/api/v1/endpoints/clubs.py:175`), công nợ (`app/api/v1/endpoints/fund_debt.py:62`, `:34`), đăng ký buổi chơi (`app/api/v1/endpoints/sessions.py:150`), khoản giữ (`app/api/v1/endpoints/fund.py:125`). Kích thước bị chặn bởi số thành viên CLB/sức chứa buổi chơi nên chưa nguy hiểm ở MVP. | Thấp | Chuyển sang `Page[...]` khi CLB lớn (đổi hợp đồng FE ↔ BE). |
| O-5 | API6 | Chưa có giới hạn tần suất cho tạo CLB, xin gia nhập, đăng ký/huỷ đăng ký buổi chơi lặp lại. | Thấp đến trung bình | Giới hạn theo người dùng cho từng luồng; phụ thuộc quyết định sản phẩm (gói Miễn phí/Pro, D-01). |
| O-6 | API8 | Image chạy bằng root, `COPY --from=ghcr.io/astral-sh/uv:latest` không ghim phiên bản (`Dockerfile:7`). Mật khẩu Postgres mẫu trong `docker-compose.yml:8` chỉ dành cho dev. | Trung bình | **Đã đóng** (§5). |
| ~~O-7~~ | API1, API5 | **Đã đóng 26/11/2026.** Ma trận thành viên CLB khác và vai thấp hơn gọi chức năng ban chủ nhiệm, sinh từ F04 §2.2: `tests/test_security_authz_matrix.py`. Tìm ra và sửa F-9. | — | — |
| O-8 | API2 | Một khoá ký JWT, chưa có quy trình xoay khoá (`kid`). | Thấp | **Đã đóng** (§5). |
| O-9 | API8 | `/health` chỉ là liveness và trả tên môi trường (`app/main.py:62`); chưa có readiness kiểm tra DB/Redis nên cảnh báo "sức khoẻ" hiện dựa vào `up` và tỉ lệ 5xx. | Thấp | **Đã đóng** (§5). |
| O-10 | — | Chưa quét phụ thuộc (pip-audit / Dependabot) và chưa quét secret trong CI. `loadtest/fixtures.json` (access token dev sống 15 phút) từng bị commit ở `67f8182` trên nhánh này; đã gỡ khỏi index. | Thấp | **Đã đóng** (§5). |

## 4. Thay đổi trong đợt này

| Mã | Sửa | Mã nguồn | Test |
|---|---|---|---|
| F-1 | Từ chối `JWT_SECRET` ngắn hơn 32 ký tự ngoài dev/test | `app/core/security.py:29` | `tests/test_security_hardening.py:72` |
| F-2 | Giới hạn kích thước body (413), biến `MAX_BODY_BYTES` | `app/core/hardening.py:23` | `tests/test_security_hardening.py:21`, `:33` |
| F-3 | Trần số kênh mỗi WebSocket, biến `WS_MAX_CHANNELS` | `app/api/v1/endpoints/ws.py:89` | `tests/test_security_hardening.py:83` |
| F-4 | Header bảo mật trên mọi response | `app/core/hardening.py:89` | `tests/test_security_hardening.py:46` |
| F-5 | Tắt `/docs`, `/redoc`, `/openapi.json` ở production | `app/main.py:38` | `tests/test_security_hardening.py:58` |
| F-6 (O-1) | IP thật sau reverse proxy, biến `TRUSTED_PROXIES` | `app/core/client_ip.py:41`, `app/core/deps.py:80`, `app/api/v1/endpoints/fund_payments.py:116` | `tests/test_request_limits.py:59`, `:71`, `:88` |
| F-7 (O-2) | Rate limit chung theo người dùng / IP, biến `RATE_LIMIT_USER_PER_MINUTE`, `RATE_LIMIT_IP_PER_MINUTE` | `app/core/throttle.py:60`, `app/api/v1/router.py:27` | `tests/test_request_limits.py:106`, `:129`, `:147` |
| F-8 (O-3) | WebSocket: số socket mỗi người dùng, kích thước và tần suất khung | `app/core/ws_guard.py`, `app/api/v1/endpoints/ws.py:97`, `:117`, `:124` | `tests/test_request_limits.py:167`, `:206`, `:227` |
| F-9 | Người ghi điểm phải còn là thành viên đang hoạt động (bắt đầu, ghi điểm, chuyển khoá, QR, huỷ trận đang mở) | `app/services/matches/service.py:548`, `app/services/matches/live.py:59` | `tests/test_security_authz_matrix.py:333` |

Lưu ý khi triển khai: F-6 cần đặt `TRUSTED_PROXIES` bằng địa chỉ của reverse proxy/load balancer; để trống thì sau proxy mọi người dùng vẫn chung một IP (như trước, không kém an toàn hơn), đặt `0.0.0.0/0` thì ai cũng giả được IP. App mobile cần xử lý mã đóng WebSocket 4429 (kết nối lại sau ít nhất 60 giây) và 1009 (F-8).

Lưu ý khi triển khai: F-1 làm API **không khởi tạo được token** nếu staging/production đang dùng `JWT_SECRET` ngắn hơn 32 ký tự; kiểm tra biến môi trường trước khi phát hành.

## 5. Đóng việc vận hành (O-6, O-8, O-9, O-10) và xoay secret webhook ngân hàng

Ngày 26/11/2026. Đường dẫn tính từ `badmintonhub-be/` (trừ CI và `.gitleaks.toml` ở gốc repo).

| Mã | Đã làm | Mã nguồn | Kiểm chứng |
|---|---|---|---|
| O-6 | Image chạy bằng user `app` (uid/gid 10001), mã nguồn và `.venv` thuộc root (chỉ đọc với `app`). `uv` ghim **`0.9.5` kèm digest** `sha256:f459f6f7…e289b7` (kiểm bằng `docker pull`, image tạo ngày 21/10/2025). `UV_NO_SYNC=1` để `uv run` không ghi vào venv lúc chạy. Thêm `.dockerignore`: `.env`, `.venv`, `tests/`, `e2e/`, `loadtest/`, `ops/` không còn bị `COPY . .` đưa vào image (trước đây `.env` ở máy build lọt vào image). | `Dockerfile:10`, `:29`; `.dockerignore` | `docker build` thành công; trong container `id` → `uid=10001(app)`, `import app.main` và `alembic --help` chạy được, không có `/app/.env`. Image `python:3.12-slim` chưa ghim digest (cập nhật bản vá hệ điều hành theo tag). |
| O-8 | Header `kid` (biến `JWT_KID`, rỗng = không gắn) và danh sách khoá kiểm tra `JWT_PREVIOUS_SECRETS` dạng `kid:secret,…`. Token có `kid` chỉ được thử đúng khoá đó, `kid` lạ bị từ chối. Token **không có `kid`** (phát trước lần xoay đầu) thử khoá hiện tại trước, rồi đến các khoá cũ. Khoá cũ cũng phải dài ≥ 32 ký tự ngoài dev/test; sai định dạng → `SERVER_MISCONFIGURED`. Quy trình xoay ghi ở `.env.example`. | `app/core/security.py:42`, `:64`, `:95`; `app/core/config.py` (`jwt_kid`, `jwt_previous_secrets`) | `tests/test_ops_security.py:35` (xoay rồi kiểm tra, bỏ khoá cũ thì token cũ hết hiệu lực), `:79` (token không `kid` vẫn hợp lệ với khoá hiện tại), `:92` (cấu hình sai), `:103` (phiên đăng nhập thật qua `/auth/me` sống qua lần xoay) |
| O-9 | `GET /health` vẫn là liveness, chỉ trả `env` ở development/test. Thêm `GET /health/ready`: `SELECT 1` tới Postgres và `PING` tới Redis, mỗi phép tối đa 2 giây; lỗi → 503 `{"status":"fail","checks":{…}}`, lý do chỉ ghi log `readiness_check_failed`. Alert mới `BhApiNotReady` (blackbox exporter, job `badmintonhub-api-ready`). | `app/core/health.py`; `ops/prometheus/alerts.yml`, `scrape.example.yml`, `ops/README.md` | `tests/test_ops_security.py:117`, `:124`, `:140`; `promtool check rules` (24 rule), `promtool test rules alerts.test.yml` và `promtool check config` đều SUCCESS (chạy bằng image `prom/prometheus:v2.53.0`) |
| O-10 | CI thêm job `dependency-audit`: `uv export --frozen` (có hash) rồi `uvx pip-audit@2.9.0 --strict --disable-pip`; job `secret-scan`: `gitleaks/gitleaks-action` v2.3.9 ghim theo commit `ff98106e…`, gitleaks `8.18.4`, cấu hình `.gitleaks.toml` (luật mặc định + allowlist cho test, lock file, secret e2e cục bộ và placeholder toàn số 0). | `.github/workflows/backend.yml`, `.gitleaks.toml` | Chạy cục bộ 26/11/2026: pip-audit trên 201 gói đã khoá → *No known vulnerabilities found* (không cần ignore). gitleaks `--no-git` trên các tệp được theo dõi với `.gitleaks.toml` → 0 phát hiện (các phát hiện còn lại nằm trong `.venv`/`build` không commit). |
| F08 | Xoay secret webhook ngân hàng (BR-08-14, ROADMAP Sprint 4 "*Chưa:* xoay vòng 2 secret"): `PUT /clubs/{club_id}/fund/bank-account` nhận `rotate_webhook_secret: true` (cùng nhà cung cấp) → trả secret mới một lần, secret cũ vẫn được chấp nhận **24 giờ**. Xoay lần nữa trong 24 giờ thì bỏ secret cũ nhất (tối đa 2). Đổi nhà cung cấp hoặc tắt webhook thì xoá secret cũ. Webhook so chữ ký với mọi secret còn hiệu lực bằng `hmac.compare_digest`. Migration **0018**: `funds.webhook_secret_prev_enc`, `funds.webhook_secret_prev_expires_at`. | `app/services/fund/funds.py:72`, `:314`; `app/services/fund/reconciliation.py:177`; `alembic/versions/0018_fund_webhook_secret_rotation.py` | `tests/test_ops_security.py:179`, `:234` |

**Còn lưu ý.**
- `secret-scan` nằm trong workflow `backend`, nên chỉ chạy khi commit đụng `badmintonhub-be/**`, `docs/backend/**`, workflow hoặc `.gitleaks.toml`; commit chỉ sửa app Flutter không được quét. Action chỉ quét các commit của lần push/PR, không quét lại lịch sử cũ (token dev ở `67f8182` đã hết hạn).
- `JWT_SECRET` còn là khoá dẫn xuất cho mã QR check-in (`app/services/sessions/registrations.py:72`), QR xác nhận trận (`app/services/matches/confirm_qr.py:13`), và chỉ khi thiếu `FIELD_ENCRYPTION_KEY` thì cho `account_no_hash` / khoá Fernet dev. Xoay `JWT_SECRET` làm mất hiệu lực QR đang hiển thị; staging/production **phải** đặt `FIELD_ENCRYPTION_KEY` riêng trước khi xoay, nếu không webhook ngân hàng không tìm ra quỹ.

