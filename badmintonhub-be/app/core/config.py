from pydantic_settings import BaseSettings, SettingsConfigDict

JWT_SECRET_PLACEHOLDERS = {"", "change-me-in-prod", "change-me"}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "BadmintonHub API"
    api_v1_prefix: str = "/api/v1"
    environment: str = "development"  # development | test | staging | production
    log_json: bool = False  # true in staging/prod (structlog JSON renderer)

    # Dev ports: docs/backend/README.md (5432/6379/8080 are taken on the dev machine).
    database_url: str = "postgresql+asyncpg://badminton:badminton@localhost:5435/badmintonhub"
    redis_url: str = "redis://localhost:6380/0"

    # Comma-separated browser origins allowed by CORS (Flutter web / dev tools).
    cors_origins: str = "http://localhost:8092,http://127.0.0.1:8092"

    # Optional: directory of a built Flutter web app served at "/" (single-origin demo/tunnel).
    web_dir: str = ""

    # --- JWT -------------------------------------------------------------
    jwt_secret: str = ""
    jwt_algorithm: str = "HS256"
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

    # --- Social login (placeholders only; real values come from env) ------
    # Comma-separated OAuth client ids accepted as `aud` of a Google id_token
    # (web + Android + iOS client ids).
    google_client_id: str = ""
    # Comma-separated Apple audiences: iOS bundle id + Services ID (Android web flow).
    apple_client_id: str = ""
    facebook_app_id: str = ""
    facebook_app_secret: str = ""
    facebook_graph_version: str = "v21.0"

    # Fernet key for *_enc columns (ARCHITECTURE §8). Dev derives one from jwt_secret.
    field_encryption_key: str = ""
    # Apple: Sign in with Apple server-to-server (code exchange + token revoke on deletion).
    apple_team_id: str = ""
    apple_key_id: str = ""
    apple_private_key: str = ""  # contents of the .p8 (PEM)

    # --- Legal (BR-01-30) ---------------------------------------------------
    terms_version: str = "2026-11"
    privacy_version: str = "2026-11"

    # --- Bank webhook (F08 BR-08-14) -----------------------------------------
    # Source IPs of the reconciliation provider; empty = allow any (signature still required).
    bank_webhook_ip_allowlist: list[str] = []

    # --- Account deletion (F02 BR-02-26) -------------------------------------
    account_purge_after_hours: int = 72

    @property
    def is_dev(self) -> bool:
        return self.environment in {"development", "test"}

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def google_client_ids(self) -> list[str]:
        return [c.strip() for c in self.google_client_id.split(",") if c.strip()]

    @property
    def apple_client_ids(self) -> list[str]:
        return [c.strip() for c in self.apple_client_id.split(",") if c.strip()]


settings = Settings()
