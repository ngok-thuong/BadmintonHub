from pydantic_settings import BaseSettings, SettingsConfigDict

JWT_SECRET_PLACEHOLDERS = {"", "change-me-in-prod", "change-me"}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "BadmintonHub API"
    api_v1_prefix: str = "/api/v1"
    environment: str = "development"

    database_url: str = "postgresql+asyncpg://badminton:badminton@localhost:5432/badmintonhub"
    redis_url: str = "redis://localhost:6379/0"

    # Comma-separated browser origins allowed by CORS (Flutter web / dev tools).
    cors_origins: str = "http://localhost:8092,http://127.0.0.1:8092"

    # --- JWT -------------------------------------------------------------
    jwt_secret: str = ""
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30

    # --- Social login (placeholders only; real values come from env) ------
    # Comma-separated OAuth client ids accepted as `aud` of a Google id_token
    # (web + Android + iOS client ids).
    google_client_id: str = ""
    facebook_app_id: str = ""
    facebook_app_secret: str = ""
    facebook_graph_version: str = "v21.0"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def google_client_ids(self) -> list[str]:
        return [c.strip() for c in self.google_client_id.split(",") if c.strip()]


settings = Settings()
