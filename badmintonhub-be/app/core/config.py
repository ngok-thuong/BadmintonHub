from pydantic_settings import BaseSettings, SettingsConfigDict

JWT_SECRET_PLACEHOLDERS = {"", "change-me-in-prod", "change-me"}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "BadmintonHub API"
    api_v1_prefix: str = "/api/v1"
    environment: str = "development"  # development | test | staging | production
    log_json: bool = False  # true in staging/prod (structlog JSON renderer)
    # Bearer token for GET /metrics (Prometheus). Empty = open in development/test only.
    metrics_token: str = ""
    # Largest accepted request body (413 above it). No endpoint takes uploads.
    max_body_bytes: int = 1_048_576
    # Channels one WebSocket may hold (its own user:{id} channel included).
    ws_max_channels: int = 50

    # --- Request-layer limits (SECURITY_REVIEW O-1 … O-3) -------------------
    # Comma-separated IPs / CIDRs of the reverse proxies in front of the API. Only when the
    # direct peer is one of them is X-Forwarded-For read (rightmost untrusted hop). Empty =
    # trust nobody: the peer address is the client.
    trusted_proxies: str = ""
    # Global sliding limits per minute on /api/v1 (0 = off): per user for a valid access
    # token, otherwise per client IP. Generous on purpose: specific limits (OTP, login…)
    # stay the real defence; this one stops a single client flooding the API.
    rate_limit_user_per_minute: int = 600
    rate_limit_ip_per_minute: int = 3000
    # WebSocket: concurrent sockets per user (all instances), largest client frame, client
    # frames per minute per socket. Also run uvicorn with --ws-max-size 65536.
    ws_max_connections_per_user: int = 10
    ws_max_frame_bytes: int = 65536
    ws_max_frames_per_minute: int = 120

    # Dev ports: docs/backend/README.md (5432/6379/8080 are taken on the dev machine).
    # F07 platform.venue.manage (POST /admin/venues/import): comma-separated admin emails.
    platform_admin_emails: str = ""

    # --- F09 media (docs/qa-2026-12-09/f09/DECISIONS.md D-09-01…03) ----------------------
    # ``local``: files under media_local_dir, upload / read URLs signed with HMAC and served by
    # the API itself (dev, tests, QA). An S3 / MinIO adapter plugs into the same interface.
    media_storage: str = "local"
    media_local_dir: str = "var/media"
    media_url_secret: str = ""  # falls back to jwt_secret
    media_upload_ttl_seconds: int = 900  # BR-09-10: presigned URLs live 15 minutes
    media_read_ttl_seconds: int = 3600  # NFR-09-03
    # Absolute origin put in front of media URLs; empty = the origin of the API request.
    media_base_url: str = ""
    # ``arq``: complete enqueues the media_process job; ``inline``: processed in the request.
    media_process: str = "arq"
    # ``auto``: ffmpeg when on PATH, otherwise ``simulate`` (copy + declared duration).
    media_transcoder: str = "auto"
    # BR-09-20 image / frame moderation has no provider yet: every file scores this value.
    media_moderation_stub_score: float = 0.0
    # Largest accepted blob PUT (BR-09-08 video 200 MB); BodyLimitMiddleware lets these through.
    media_blob_max_bytes: int = 200 * 1024 * 1024
    # POST /webhooks/media/{provider}: HMAC-SHA256 key of a managed transcode / moderation
    # service (Q-02). Empty = the webhook answers 503 (self-hosted ffmpeg needs none).
    media_webhook_secret: str = ""

    database_url: str = "postgresql+asyncpg://badminton:badminton@localhost:5435/badmintonhub"
    redis_url: str = "redis://localhost:6380/0"
    # PermissionService cache (per club + user, invalidated on commit). 0 disables it.
    permission_cache_ttl_seconds: int = 30
    permission_cache_timeout_seconds: float = 0.25  # slower Redis = read from the DB

    # Comma-separated browser origins allowed by CORS (Flutter web / dev tools).
    cors_origins: str = "http://localhost:8092,http://127.0.0.1:8092"

    # Optional: directory of a built Flutter web app served at "/" (single-origin demo/tunnel).
    web_dir: str = ""

    # --- JWT -------------------------------------------------------------
    jwt_secret: str = ""
    jwt_algorithm: str = "HS256"
    # Key rotation (SECURITY_REVIEW O-8): `kid` header of tokens signed with jwt_secret
    # (empty = no header), and the keys still accepted while old tokens expire, as
    # comma-separated "kid:secret" pairs. A token without `kid` is checked against
    # jwt_secret first, then the previous keys.
    jwt_kid: str = ""
    jwt_previous_secrets: str = ""
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30  # idle lifetime (BR-01-22)
    refresh_token_max_age_days: int = 180  # absolute lifetime from auth_sessions.created_at
    refresh_reuse_grace_seconds: int = 30  # BR-01-23
    max_sessions_per_user: int = 10  # BR-01-25

    # --- OTP (F01 BR-01-01 … BR-01-09) -------------------------------------
    otp_pepper: str = ""  # HMAC key for otp code_hash; falls back to jwt_secret in development
    otp_ttl_seconds: int = 300
    otp_resend_after_seconds: int = 60
    otp_max_resends: int = 3
    otp_max_attempts: int = 5
    otp_resend_window_seconds: int = 1800  # an expired challenge can be resent for 30 min
    otp_lock_after_exhausted: int = 3  # consecutive exhausted challenges -> lock the phone
    otp_lock_minutes: int = 30
    otp_lock_repeat_hours: int = 24
    # Echo the code in the /otp/request response. Never honoured outside development/test.
    otp_debug_echo: bool = False
    # App Review demo phone (BR-01-14): fixed code, only when review_mode is on.
    review_mode: bool = False
    review_phone: str = ""
    review_code: str = ""

    sms_provider: str = "console"  # console | esms | speedsms
    # SpeedSMS (speedsms.vn): access token from the dashboard; sms_type 2=CSKH 3=brandname 4=random
    speedsms_access_token: str = ""
    speedsms_sender: str = ""  # brandname, required for sms_type=3
    speedsms_sms_type: int = 2
    # eSMS (esms.vn): ApiKey + SecretKey; brandname optional (sms_type 8 = no brandname)
    esms_api_key: str = ""
    esms_secret_key: str = ""
    esms_brandname: str = ""
    esms_sms_type: str = "8"
    zalo_provider: str = "console"  # console | disabled

    # --- Login methods (F01 UC-01-08) ----------------------------------------
    # Comma-separated subset of: email (email OTP), password (email + password), phone,
    # google, facebook. Phone OTP stays in the code but is off by default (SMS costs money);
    # turning it back on needs no code change.
    login_methods: str = "email,password,google,facebook"

    # --- Password (F01 UC-01-10, UC-01-11; BR-01-44 … BR-01-48) -------------------
    password_min_length: int = 8
    password_max_length: int = 128
    password_max_failures: int = 5  # failures per email within password_lock_minutes …
    password_lock_minutes: int = 15  # … lock that email this long (PASSWORD_LOCKED)
    password_ip_max_failures: int = 30  # failures per IP within password_lock_minutes
    # First password without re-authentication only from a session this young.
    password_fresh_session_minutes: int = 15

    # --- Email OTP (UC-01-08, BR-01-31 … BR-01-37) ----------------------------
    # console: log the masked address (and the code only with OTP_DEBUG_ECHO in development);
    # real: send through the providers in EMAIL_PROVIDER_ORDER.
    email_sender: str = "console"  # console | real
    email_provider_order: str = "resend,brevo"
    resend_api_key: str = ""
    brevo_api_key: str = ""
    # SMTP (provider "smtp" in EMAIL_PROVIDER_ORDER): Gmail + App Password needs no own domain.
    smtp_host: str = "smtp.gmail.com"
    smtp_port: int = 465
    smtp_security: str = "ssl"  # ssl (465) | starttls (587) | none
    smtp_username: str = ""  # the Gmail address
    smtp_password: str = ""  # 16-character Google App Password (not the account password)
    smtp_from: str = ""  # default = smtp_username (Gmail rewrites any other From anyway)
    email_from: str = "SmashClub <no-reply@mail.smashclub.app>"
    email_timeout_seconds: float = 5.0
    # Delays before the retries of one send (BR-01-34: 1 s, 5 s, 20 s, providers alternate).
    email_retry_delays: str = "1,5,20"
    # arq: enqueue send_email_otp for the worker; inline: send inside the request (dev only).
    email_dispatch: str = "arq"  # arq | inline
    # BR-01-32 quotas
    email_otp_per_hour: int = 5
    email_otp_per_day: int = 10
    email_otp_per_ip_hour: int = 20
    email_otp_per_device_hour: int = 10
    email_daily_quota: int = 100  # free daily quota of the primary provider (Resend: 100)
    email_daily_cap_pct: int = 80  # hard stop at 80 % of the free quota
    email_quota_warn_pct: int = 70  # BR-01-36 warning
    email_captcha_quota_pct: int = 50  # BR-01-33: CAPTCHA once 50 % of the quota is used
    email_captcha_ip_distinct: int = 3  # BR-01-33: ≥ 3 different emails from one IP in 1 h
    email_lock_after_exhausted: int = 3  # BR-01-35: 3 exhausted challenges in 24 h …
    email_lock_minutes: int = 30  # … lock the address for 30 min
    email_suppression_days: int = 30  # hard bounce / complaint
    email_mx_check: bool = True  # BR-01-31 (off in tests)
    email_mx_timeout_seconds: float = 2.0
    # Webhook secrets: Resend (Svix, "whsec_…") and a random token for Brevo (?token=…).
    resend_webhook_secret: str = ""
    brevo_webhook_token: str = ""
    # Client attestation (UC-01-08 step 4)
    app_check_required: bool = False
    firebase_project_number: str = ""  # enables App Check verification when set
    turnstile_secret: str = ""  # Cloudflare Turnstile siteverify secret
    # App Review demo email (BR-01-37): fixed address + REVIEW_CODE, only with REVIEW_MODE.
    review_email: str = ""

    # --- Social login (placeholders only; real values come from env) ------
    # Comma-separated OAuth client ids accepted as `aud` of a Google id_token
    # (web + Android + iOS client ids).
    google_client_id: str = ""
    facebook_app_id: str = ""
    facebook_app_secret: str = ""
    facebook_graph_version: str = "v21.0"

    # Fernet key for *_enc columns (ARCHITECTURE §8). Dev derives one from jwt_secret.
    field_encryption_key: str = ""

    # --- Legal (BR-01-30) ---------------------------------------------------
    terms_version: str = "2026-11"
    privacy_version: str = "2026-11"

    # --- Bank webhook (F08 BR-08-14) -----------------------------------------
    # Source IPs of the reconciliation provider; empty = allow any (signature still required).
    bank_webhook_ip_allowlist: list[str] = []

    # --- Push (F11 BR-11-01 … BR-11-16) --------------------------------------
    # Path of the Firebase service-account JSON (never committed). Empty = no-op sender that
    # only logs, so dev and tests never reach FCM.
    fcm_credentials_file: str = ""
    fcm_timeout_seconds: float = 10.0
    fcm_retry_delays: str = "1,4,16"  # BR-11-14: 429 / 5xx

    # --- Account deletion (F02 BR-02-26) -------------------------------------
    account_purge_after_hours: int = 72

    @property
    def is_dev(self) -> bool:
        return self.environment in {"development", "test"}

    @property
    def docs_enabled(self) -> bool:
        """Swagger UI / ReDoc / openapi.json: everywhere except production (the contract ships
        as the committed ``openapi.json``)."""
        return self.environment != "production"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def login_method_list(self) -> list[str]:
        return [m.strip().lower() for m in self.login_methods.split(",") if m.strip()]

    def login_enabled(self, method: str) -> bool:
        return method in self.login_method_list

    @property
    def email_provider_list(self) -> list[str]:
        return [p.strip().lower() for p in self.email_provider_order.split(",") if p.strip()]

    @property
    def email_retry_delay_list(self) -> list[float]:
        return [float(d) for d in self.email_retry_delays.split(",") if d.strip()]

    @property
    def fcm_retry_delay_list(self) -> list[float]:
        return [float(d) for d in self.fcm_retry_delays.split(",") if d.strip()]

    @property
    def email_daily_cap(self) -> int:
        return self.email_daily_quota * self.email_daily_cap_pct // 100

    @property
    def google_client_ids(self) -> list[str]:
        return [c.strip() for c in self.google_client_id.split(",") if c.strip()]


settings = Settings()
