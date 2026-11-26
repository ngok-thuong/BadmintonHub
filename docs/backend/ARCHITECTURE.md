# Kiến trúc backend

## 1. Bức tranh tổng thể
```mermaid
flowchart LR
  subgraph Clients
    APP[App Flutter<br/>iOS / Android]
    WEB[Web landing<br/>deep link /s /c]
  end
  subgraph Edge
    LB[Reverse proxy<br/>TLS, gzip, rate-limit IP]
  end
  subgraph Backend[badmintonhub-be]
    API[api<br/>FastAPI + WebSocket]
    WK[worker<br/>ARQ jobs]
    SCH[scheduler<br/>ARQ cron]
    MW[media-worker<br/>ffmpeg]
  end
  PG[(PostgreSQL 16<br/>PostGIS)]
  RD[(Redis 7<br/>cache, pubsub, queue)]
  S3[(S3 / MinIO<br/>media)]
  subgraph External
    FCM[FCM / APNs]
    SMS[SMS / Zalo ZNS<br/>OTP]
    BANK[Dịch vụ báo Có<br/>VietQR webhook]
    GP[Google Play<br/>Developer API + RTDN]
    AS[App Store<br/>Server API + ASN v2]
    OAUTH[Google / Facebook<br/>Sign-in]
  end
  APP -- HTTPS REST / WSS --> LB --> API
  WEB --> LB
  API --> PG & RD & S3
  WK --> PG & RD & S3 & FCM & SMS & GP & AS
  SCH --> RD
  MW --> S3 & PG
  BANK -- webhook --> LB
  GP -- Pub/Sub push --> LB
  AS -- notification --> LB
  API --> OAUTH
```

**Lý do chọn modular monolith:**
- Đội nhỏ, domain gắn chặt với nhau (buổi → trận → Elo → quỹ).
- Cần transaction xuyên domain, ví dụ tất toán buổi phải sinh `charges` và bút toán trong cùng một transaction.

Mỗi module có ranh giới rõ ràng: chỉ gọi nhau qua service công khai, hoặc qua sự kiện. Không module nào truy vấn trực tiếp bảng của module khác. Nhờ vậy sau này tách thành service riêng sẽ dễ.

## 2. Cấu trúc thư mục
```
badmintonhub-be/
  app/
    main.py                  # tạo FastAPI app, middleware, mount routers, lifespan
    core/
      config.py              # pydantic-settings (biến môi trường, §9)
      db.py                  # async engine, session factory, UnitOfWork
      security.py            # JWT, băm token, mã hoá cột (Fernet/KMS)
      deps.py                # get_db, current_user, require(perm), step_up(...)
      permissions.py         # đăng ký permission key, ma trận vai trò (từ F04)
      errors.py              # AppError(code, http, message, details) và các handler
      pagination.py          # cursor encode/decode
      idempotency.py         # header Idempotency-Key
      events.py              # outbox: publish(event) trong cùng transaction
      realtime.py            # WebSocket hub, Redis pub/sub
      logging.py             # structlog JSON, trace id
    api/v1/
      router.py              # include các router dưới đây
      auth.py  me.py  players.py  clubs.py  members.py  roles.py  audit.py
      sessions.py  matches.py  ratings.py  venues.py  bookings.py
      funds.py  expenses.py  posts.py  media.py  invites.py
      notifications.py  search.py  billing.py  webhooks.py  ws.py
    models/                  # SQLAlchemy 2 Declarative, 1 file mỗi domain (ERD §13)
      identity.py profile.py rating.py club.py venue.py session.py match.py
      fund.py social.py invite.py notification.py billing.py audit.py infra.py
    schemas/                 # Pydantic v2 (DTO vào/ra), cùng tên với models
    repositories/            # truy vấn SQLAlchemy theo aggregate (không chứa logic nghiệp vụ)
    services/                # nghiệp vụ, xem MODULES.md
      identity/ profile/ rating/ clubs/ rbac/ sessions/ matches/ venues/
      fund/ social/ invites/ notifications/ search/ billing/ media/
    integrations/            # adapter ra bên ngoài, có interface để mock khi test
      sms.py zalo.py fcm.py storage.py bank_provider.py google_play.py app_store.py oauth.py
    workers/
      __init__.py            # WorkerSettings (ARQ): functions + cron_jobs
      jobs/*.py              # 1 file mỗi nhóm job (ASYNC-INTEGRATIONS.md §1)
    scripts/
      seed_canon.py          # seed dữ liệu theo CANON.md
  alembic/versions/          # migration (DATABASE.md §3)
  tests/
    unit/ integration/ contract/ factories.py conftest.py
```

## 3. Các tầng và luồng một request
```mermaid
sequenceDiagram
  participant C as Client
  participant R as Router (api/v1)
  participant D as Deps
  participant S as Service
  participant Repo as Repository
  participant DB as Postgres
  participant O as Outbox
  C->>R: POST /invites/8QXK2M/accept (Idempotency-Key)
  R->>D: current_user, require("session.register"), idempotency
  D-->>R: user, ctx(club, role, standing, plan)
  R->>S: InviteService.accept(ctx, code)
  S->>Repo: lock session FOR UPDATE, đếm slot
  Repo->>DB: SELECT … FOR UPDATE
  S->>Repo: insert session_registration
  S->>O: publish(SessionRegistered)
  S-->>R: RegistrationOut
  R-->>C: 201 {status: registered, slot_no: 8}
  Note over O: worker đọc outbox, gửi push, phát realtime session:{id}
```

| Tầng | Được làm | Không được làm |
|---|---|---|
| **Router** | Parse và validate input (Pydantic), gọi đúng 1 hàm service, map kết quả sang schema ra | Chứa logic nghiệp vụ, truy vấn DB trực tiếp |
| **Deps** | Xác thực, tải ngữ cảnh CLB, kiểm tra quyền, step-up, idempotency | Ghi dữ liệu |
| **Service** | Quy tắc nghiệp vụ (BR-xx), điều phối repository, phát sự kiện, ném `AppError` | Biết về HTTP |
| **Repository** | Truy vấn SQLAlchemy, khoá hàng | Ra quyết định nghiệp vụ |
| **Model** | Map bảng, ràng buộc khai báo | Chứa logic |

**UnitOfWork:** mỗi request ghi dữ liệu chạy trong một transaction (`async with uow:`). Sự kiện outbox được ghi trong cùng transaction đó, nên commit hay rollback thì cả hai cùng theo.

## 4. Xác thực
- **Đăng nhập:** OTP qua SMS hoặc Zalo, Google, Facebook (F01; không Apple, không mật khẩu). Server cấp:
  - **Access token** JWT, sống 15 phút, ký HS256 (dev) hoặc ES256 (prod). Claims: `sub`, `sid` (auth_session), `iat`, `exp`, `ver`.
  - **Refresh token** ngẫu nhiên 256 bit, sống 30 ngày, **xoay vòng mỗi lần dùng**. Server chỉ lưu `refresh_token_hash` (SHA-256) và `prev_refresh_token_hash`. Nếu một refresh token cũ bị dùng lại (phát hiện qua prev hash), server **thu hồi cả phiên** (BR-01-23).
- **Thu hồi phiên tức thời:** lưu `auth_sessions.revoked_at`, kèm danh sách chặn `sid` trong Redis có TTL bằng thời gian sống còn lại của access token.
- **WebSocket:** xác thực bằng access token gửi trong message đầu tiên (không đưa vào query string để tránh lộ trong log).

## 5. Phân quyền (RBAC theo CLB)
`require(permission, club_from=...)` là dependency dùng cho mọi endpoint thuộc CLB:
1. Xác định `club_id` từ path, hoặc từ tài nguyên (session, fund, post…).
2. Tải **ngữ cảnh thành viên:** `club_members.status`, `standing`, vai trò hiệu lực, `scope`, `member_permission_overrides` còn hạn, `clubs.plan`. Cache Redis key `ctx:{club}:{user}`, TTL 60 giây, xoá ngay khi có sự kiện `RoleChanged`, `StandingChanged` hoặc `PlanChanged`.
3. Kiểm tra theo thứ tự:
   1. thành viên còn hoạt động;
   2. ma trận vai trò (F04 §2.2);
   3. override cho phép hoặc chặn;
   4. **standing** (`restricted` mất một số quyền theo F08);
   5. **entitlement** của gói (F12; ví dụ duyệt 2 cấp chỉ có ở Pro, chờ quyết định D-01).
4. Kiểm tra **phạm vi** trong service, ví dụ `scope.approval_limit` ≥ số tiền phiếu chi.

Khoá cá nhân như `profile.self.*` không qua RBAC; chỉ kiểm tra `resource.user_id == current_user.id`. Quyền riêng tư (`elo_visibility`, `searchable`, chặn) được lọc ở repository.

## 6. Xác thực lại (step-up) cho hành động nhạy cảm
- Áp dụng cho: đổi vai trò, đổi hạn mức, duyệt chi, đảo bút toán, đổi tài khoản nhận, chuyển giao Chủ nhiệm, xoá tài khoản.
- **Luồng:**
  1. Client gọi `POST /me/step-up` với `purpose` và `payload_hash = sha256(canonical(body))`.
  2. Server tạo `step_up_challenges`.
  3. Client thực hiện sinh trắc học: thiết bị ký challenge bằng khoá trong Secure Enclave/Keystore, server kiểm bằng `devices.public_key`. Nếu không có khoá thì dùng OTP.
  4. Server trả `step_up_token`, sống 5 phút.
  5. Request thật gửi kèm header `X-Step-Up-Token`. Server kiểm tra `payload_hash` khớp với body, rồi đánh dấu `consumed_at`; token chỉ dùng được 1 lần (I-22).
- `audit_logs.step_up_id` lưu bằng chứng của bước xác thực.

## 7. Giao dịch, đồng thời và tính toàn vẹn
| Tình huống | Cách xử lý |
|---|---|
| Giữ slot buổi (nhiều người quét QR cùng lúc) | `SELECT … FROM sessions WHERE id=:id FOR UPDATE`, rồi đếm và gán `slot_no` trong transaction, kèm unique partial index (I-04). Retry tối đa 3 lần khi gặp lỗi tuần tự hoá |
| Đặt sân trùng giờ | Ràng buộc `EXCLUDE USING gist` (I-03). Bắt lỗi `23P01` và trả `409 COURT_UNAVAILABLE` |
| Ghi sổ quỹ | **Chỉ** qua `LedgerService.post(entry, lines)`: lấy `pg_advisory_xact_lock(hashtext(fund_id))`, kiểm `Σ=0` (thêm trigger deferred làm lưới an toàn, I-05), cập nhật cache số dư bằng trigger |
| Webhook ngân hàng gửi trùng | `UNIQUE(provider_txn_id)` (I-07). Trùng thì trả 200 và bỏ qua |
| Request tiền gửi lại (mạng chập chờn) | Header `Idempotency-Key` bắt buộc với các POST tạo tiền, đăng ký hoặc đặt sân. Bảng `idempotency_keys` lưu lại response trong 24 giờ |
| Ghi điểm offline đồng bộ trễ | `client_event_id` unique, `seq` do server cấp theo thứ tự nhận. Khi xung đột, khoá ghi điểm theo `scorer_device_id` quyết định nguồn đúng (F06) |
| Tính Elo | Chạy trong job nhận sự kiện `MatchConfirmed`; idempotent theo `rating_events(match_id, user_id)` |
| Audit | Trigger `BEFORE INSERT` tính `seq` và `hash` theo `club_id` dưới advisory lock; REVOKE UPDATE và DELETE (I-12) |

Mức cô lập mặc định là `READ COMMITTED`. Các nghiệp vụ tiền và slot dùng khoá tường minh như trên, không đổi mức cô lập toàn cục.

## 8. Bảo mật
- **Tầng mạng:** chỉ HTTPS; HSTS; CORS chỉ mở cho domain landing (app mobile không cần CORS).
- **Rate-limit** bằng Redis (token bucket):
  - OTP: 3 lần mỗi 15 phút cho một SĐT, 10 lần mỗi giờ cho một IP;
  - tra mã mời: 10 lần mỗi phút cho một IP;
  - đăng nhập: 20 lần mỗi giờ cho một IP;
  - API chung (đã hiện thực, `app/core/throttle.py`): `RATE_LIMIT_USER_PER_MINUTE` (mặc định 600) request mỗi phút cho một user, `RATE_LIMIT_IP_PER_MINUTE` (mặc định 3 000) cho một IP khi không có token hợp lệ; cửa sổ cố định 1 phút, 1 lượt gọi Redis mỗi request;
  - WebSocket (`app/core/ws_guard.py`): tối đa 10 socket mỗi user, khung ≤ 64 KiB, 120 khung mỗi phút mỗi socket.
- **IP thật sau proxy:** `TRUSTED_PROXIES` liệt kê IP/CIDR của reverse proxy; chỉ khi peer trực tiếp thuộc danh sách này mới đọc `X-Forwarded-For` (lấy hop không tin cậy ngoài cùng bên phải). Mọi quyết định bảo mật theo IP (hạn mức, danh sách IP webhook ngân hàng, audit) đi qua `app/core/client_ip.py`.
- **Dữ liệu nhạy cảm:** `funds.account_no_enc`, `webhook_secret_enc`, `provider_refresh_token_enc` được mã hoá bằng Fernet (dev) hoặc KMS (prod). OTP và token chỉ lưu dạng hash.
- **Webhook:** kiểm chữ ký HMAC (ngân hàng), JWT OIDC của Pub/Sub (Google Play), chữ ký JWS (App Store). Chặn IP nếu nhà cung cấp có danh sách IP.
- **Upload:** chỉ dùng presigned PUT; giới hạn MIME và dung lượng; quét kiểu file thật (magic bytes); không bao giờ phục vụ file người dùng từ domain của API.
- **Quyền riêng tư:** log không ghi SĐT đầy đủ, nội dung OTP hay token. Ẩn danh hoá khi xoá tài khoản (F02 BR-02-26). Tuân thủ Nghị định 13/2023.
- **Phụ thuộc:** `uv lock`; chạy `pip-audit` trong CI; Dependabot.

## 9. Cấu hình (biến môi trường chính)
| Biến | Ví dụ dev | Ghi chú |
|---|---|---|
| `APP_ENV` | `development` | `development`, `staging`, `production` |
| `DATABASE_URL` | `postgresql+asyncpg://badminton:badminton@localhost:5435/badmintonhub` | |
| `REDIS_URL` | `redis://localhost:6380/0` | |
| `JWT_SECRET` / `JWT_PRIVATE_KEY` | — | HS256 (dev) / ES256 (prod) |
| `FIELD_ENCRYPTION_KEY` | — | Khoá Fernet |
| `S3_ENDPOINT`, `S3_BUCKET`, `S3_ACCESS_KEY`, `S3_SECRET_KEY` | `http://localhost:9000` | MinIO khi dev |
| `FCM_CREDENTIALS_JSON` | — | Service account |
| `SMS_PROVIDER`, `SMS_API_KEY`, `ZALO_ZNS_*` | `console` | `console` thì chỉ in OTP ra log khi dev. Chỉ dùng khi `LOGIN_METHODS` có `phone` |
| `LOGIN_METHODS` | `email,password,google,facebook` | Phương thức đăng nhập đang bật (`email` = mã OTP email, `password` = email + mật khẩu và quên mật khẩu, `phone`, `google`, `facebook`). Tắt `phone` thì mọi yêu cầu OTP SĐT trả `LOGIN_METHOD_DISABLED` (F01 UC-01-08) |
| `OTP_PEPPER` | — (dev dùng `JWT_SECRET`) | Khoá HMAC của `code_hash`, bắt buộc ở staging/prod |
| `EMAIL_SENDER` | `console` | `console` (log email đã che; mã chỉ in khi `OTP_DEBUG_ECHO=true` ở môi trường dev) hoặc `real` |
| `EMAIL_PROVIDER_ORDER` | `resend,brevo` | Thứ tự nhà cung cấp; chỉ chuyển khi lỗi mạng / timeout / 429 / 5xx / hết quota (BR-01-34) |
| `RESEND_API_KEY`, `BREVO_API_KEY` | — | Bí mật, chỉ đặt trong `.env` / secret manager |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURITY`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM` | `smtp.gmail.com`, `465`, `ssl`, —, —, = username | Nhà cung cấp `smtp` trong `EMAIL_PROVIDER_ORDER` (Gmail + App Password, không cần tên miền; xem EMAIL-SETUP §0). Mật khẩu là bí mật |
| `EMAIL_FROM` | `SmashClub <no-reply@mail.smashclub.app>` | Địa chỉ gửi trên subdomain riêng (xem `EMAIL-SETUP.md`) |
| `EMAIL_DISPATCH` | `arq` | `arq` = job nền `send_email_otp` (cần worker); `inline` = gửi ngay trong request (chỉ dev) |
| `EMAIL_TIMEOUT_SECONDS`, `EMAIL_RETRY_DELAYS` | `5`, `1,5,20` | Timeout mỗi lần gọi và độ trễ các lần thử lại (xen kẽ nhà cung cấp) |
| `EMAIL_OTP_PER_HOUR`, `EMAIL_OTP_PER_DAY`, `EMAIL_OTP_PER_IP_HOUR`, `EMAIL_OTP_PER_DEVICE_HOUR` | `5`, `10`, `20`, `10` | Hạn mức BR-01-32 |
| `EMAIL_DAILY_QUOTA`, `EMAIL_DAILY_CAP_PCT`, `EMAIL_QUOTA_WARN_PCT`, `EMAIL_CAPTCHA_QUOTA_PCT` | `100`, `80`, `70`, `50` | Hạn mức miễn phí/ngày (UTC) của nhà cung cấp chính; dừng ở 80 %, cảnh báo ở 70 %, bắt CAPTCHA từ 50 % |
| `EMAIL_CAPTCHA_IP_DISTINCT`, `EMAIL_LOCK_AFTER_EXHAUSTED`, `EMAIL_LOCK_MINUTES`, `EMAIL_SUPPRESSION_DAYS` | `3`, `3`, `30`, `30` | BR-01-33, BR-01-35, thời gian chặn gửi sau bounce cứng / complaint |
| `EMAIL_MX_CHECK`, `EMAIL_MX_TIMEOUT_SECONDS` | `true`, `2` | Kiểm tra MX (cache Redis 24 giờ; DNS lỗi / timeout thì cho qua) |
| `RESEND_WEBHOOK_SECRET`, `BREVO_WEBHOOK_TOKEN` | — | `whsec_…` của Resend (Svix); token ngẫu nhiên trong `?token=` của webhook Brevo. Chưa đặt thì webhook luôn trả 401 |
| `APP_CHECK_REQUIRED`, `FIREBASE_PROJECT_NUMBER` | `false`, — | Có số project thì kiểm Firebase App Check; `APP_CHECK_REQUIRED=true` thì thiếu / sai trả `CLIENT_ATTESTATION_FAILED`, ngược lại chuyển sang CAPTCHA |
| `TURNSTILE_SECRET` | — | Cloudflare Turnstile (CAPTCHA dự phòng). Chưa đặt: dev chấp nhận mọi token, môi trường khác luôn từ chối |
| `REVIEW_MODE`, `REVIEW_EMAIL`, `REVIEW_PHONE`, `REVIEW_CODE` | `false`, —, —, — | Tài khoản demo cho App Review (mã cố định, không gửi gì, BR-01-14 / BR-01-37) |
| `BANK_PROVIDER`, `BANK_WEBHOOK_SECRET` | `mock` | Xem ASYNC-INTEGRATIONS §4 |
| `TRUSTED_PROXIES` | — (không tin ai) | IP/CIDR của reverse proxy, cách nhau dấu phẩy, ví dụ `10.0.0.0/8`. Bắt buộc đặt khi chạy sau proxy, nếu không mọi người dùng chung IP của proxy. Không bao giờ đặt `0.0.0.0/0` |
| `RATE_LIMIT_USER_PER_MINUTE`, `RATE_LIMIT_IP_PER_MINUTE` | `600`, `3000` | Hạn mức chung trên `/api/v1`; `0` = tắt |
| `WS_MAX_CONNECTIONS_PER_USER`, `WS_MAX_FRAME_BYTES`, `WS_MAX_FRAMES_PER_MINUTE`, `WS_MAX_CHANNELS` | `10`, `65536`, `120`, `50` | Giới hạn WebSocket; `0` = tắt (trừ `WS_MAX_CHANNELS`) |
| `GOOGLE_PLAY_PACKAGE`, `GOOGLE_PLAY_SA_JSON` | — | |
| `APPSTORE_ISSUER_ID`, `APPSTORE_KEY_ID`, `APPSTORE_PRIVATE_KEY`, `APPSTORE_BUNDLE_ID` | — | |
| `GOOGLE_CLIENT_ID` (nhiều client cách nhau dấu phẩy), `FACEBOOK_APP_ID`, `FACEBOOK_APP_SECRET` | — | |
| `PUBLIC_LINK_BASE` | `https://smashclub.app` | Domain deep link (đang là placeholder) |
| `SENTRY_DSN`, `OTEL_EXPORTER_OTLP_ENDPOINT` | — | |

## 10. Quan sát (observability)
- **Log:** structlog dạng JSON, mỗi request có `trace_id`. Lỗi trả về client kèm `trace` dạng `SC-<http>-<4 ký tự>` (ví dụ `SC-500-8QXK`) để tra ngược log.
- **Metrics** (Prometheus):
  - latency p50/p95 theo route;
  - số job ARQ thành công/thất bại;
  - độ trễ của outbox;
  - số webhook không khớp;
  - số push thất bại.
- **Trace:** OpenTelemetry cho FastAPI, SQLAlchemy và Redis.
- **Lỗi:** Sentry cho api, worker và media-worker.
- **Cảnh báo:**
  - outbox tồn đọng quá 1 phút;
  - có bút toán lệch (trigger chặn được thì vẫn báo);
  - tỉ lệ 5xx trên 1%;
  - webhook không khớp quá 5 lần mỗi giờ.

## 11. Kiểm thử
| Lớp | Công cụ | Mục tiêu |
|---|---|---|
| Unit | pytest, hypothesis | **Logic thuần:** công thức Elo, chia tiền và làm tròn, luật ghi điểm BWF, ghép cặp cân bằng, cân bằng bút toán (property test: mọi chuỗi nghiệp vụ đều giữ Σ=0) |
| Integration | pytest-asyncio, testcontainers (postgis/postgis:16, redis:7) | Service kèm DB thật: giữ slot đồng thời (50 task song song không vượt số slot), EXCLUDE đặt sân, webhook idempotent, trigger audit |
| Contract | schemathesis trên `/openapi.json` | Endpoint đúng schema; không có 500 với input ngẫu nhiên |
| Tiêu chí chấp nhận | pytest-bdd (tuỳ chọn) | Chuyển các kịch bản Given/When/Then ở mục 10 của mỗi F-doc thành test |
| Hiệu năng | k6 | p95 dưới 300ms ở 200 RPS cho các API đọc chính (NFR-02) |

Độ phủ mục tiêu: `services/` từ 85%; riêng `services/fund` và `services/matches` từ 95%.

## 12. Triển khai
- **Ảnh Docker:** 1 image dùng cho cả `api`, `worker` và `scheduler`, chọn vai trò bằng command; `media-worker` là image riêng có ffmpeg.
- **Môi trường:**
  - `dev`: Docker Compose;
  - `staging` và `prod`: Postgres có quản lý (có PostGIS), Redis có quản lý, S3. Đặt ở region Singapore hoặc Việt Nam để giảm độ trễ.
- **Reverse proxy và uvicorn:** đặt `TRUSTED_PROXIES` bằng địa chỉ của proxy/load balancer (API tự đọc `X-Forwarded-For`, không cần `--forwarded-allow-ips` của uvicorn). Chạy uvicorn với `--ws-max-size 65536` để khung WebSocket lớn bị chặn ngay ở tầng giao thức (mặc định của uvicorn là 16 MiB; code chặn thêm theo `WS_MAX_FRAME_BYTES` nhưng chỉ sau khi uvicorn đã đệm xong khung). Proxy phải nối IP của client vào cuối `X-Forwarded-For` (mặc định của nginx với `$proxy_add_x_forwarded_for`, của Caddy và Traefik); API bỏ qua mọi hop nằm bên trái hop không tin cậy đầu tiên tính từ phải sang.
- **Migration:** chạy một lần dưới dạng job trước khi rollout (`alembic upgrade head`). Migration phải tương thích ngược theo kiểu expand → migrate → contract.
- **CI:**
  1. ruff (lint và format);
  2. mypy (strict cho `services/`);
  3. pytest;
  4. sinh `openapi.json`, rồi so sánh với bản trước để phát hiện thay đổi phá vỡ contract;
  5. kiểm tra API-CATALOG đã được sinh lại.
- **Backup:** PITR 7 ngày cùng snapshot hằng ngày giữ 30 ngày. Định kỳ kiểm tra khôi phục mỗi quý.
