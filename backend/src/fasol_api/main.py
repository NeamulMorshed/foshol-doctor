from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

import sentry_sdk
from fastapi import FastAPI
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.cases.api.sync_router import router as sync_router
from fasol_api.cases.application.ingest_events import IngestEvents
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def create_app(settings: Settings | None = None) -> FastAPI:
    # Composition root: the only place that knows which adapter backs which port.
    settings = settings or get_settings()
    if settings.sentry_dsn:
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)
    engine = create_async_engine(settings.database_url)
    session_factory = async_sessionmaker(engine, expire_on_commit=False)

    @asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[None]:
        yield
        await engine.dispose()

    app = FastAPI(title="Fasol Doctor API", version="0.1.0", lifespan=lifespan)
    app.state.session_factory = session_factory
    app.state.ingest_events = IngestEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id)
    )
    app.include_router(sync_router)

    @app.get("/healthz")
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
