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
    sentry_dsn: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
