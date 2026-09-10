from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="FASOL_", env_file=".env", extra="ignore")

    env: str = "local"
    database_url: str = "postgresql+asyncpg://fasol_app:fasol_app_local@localhost:5432/fasol"
    migration_database_url: str = (
        "postgresql+asyncpg://fasol_owner:fasol_owner_local@localhost:5432/fasol"
    )
    sentry_dsn: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
