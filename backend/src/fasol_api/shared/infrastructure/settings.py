from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="FASOL_", env_file=".env", extra="ignore")

    env: str = "local"
    database_url: str = "postgresql+asyncpg://fasol_app:fasol_app_local@localhost:5432/fasol"
    migration_database_url: str = (
        "postgresql+asyncpg://fasol_owner:fasol_owner_local@localhost:5432/fasol"
    )
    # The outbox dispatcher's role (amendment-01 rev 2 §4.3).
    worker_database_url: str = (
        "postgresql+asyncpg://fasol_worker:fasol_worker_local@localhost:5432/fasol"
    )
    redis_url: str = "redis://localhost:6379/0"
    # tusd calls the media hooks with this in the query string (infra/docker-compose.yml).
    tusd_hook_token: str = "local-hook-token"  # noqa: S105 -- fixed local-only sentinel, not a secret
    sentry_dsn: str | None = None
    # Base64 raw Ed25519 public key that signs content packs (phase-1b Task 13). Unset: the
    # manifest still serves, but nothing can be published.
    pack_signing_public_key: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
