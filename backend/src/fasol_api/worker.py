from typing import Any

import sentry_sdk
from arq import cron
from arq.connections import RedisSettings
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.main import build_subscribers
from fasol_api.shared.infrastructure.settings import get_settings
from fasol_api.shared.messaging.dispatcher import dispatch_pending

BATCH = 500


async def startup(ctx: dict[str, Any]) -> None:
    settings = get_settings()
    if settings.sentry_dsn:
        # The dispatcher logs a dead-lettered outbox message as an error; Sentry makes it
        # an alert. The API process initialises its own (main.py).
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)
    worker_engine = create_async_engine(settings.worker_database_url)
    app_engine = create_async_engine(settings.database_url)
    ctx["engines"] = [worker_engine, app_engine]
    # The dispatcher reads every organisation's outbox as fasol_worker; subscribers write
    # as the app role inside their own org_session (amendment-01 rev 2 §4.3).
    ctx["worker_factory"] = async_sessionmaker(worker_engine, expire_on_commit=False)
    ctx["subscribers"] = build_subscribers(async_sessionmaker(app_engine, expire_on_commit=False))


async def shutdown(ctx: dict[str, Any]) -> None:
    for engine in ctx.get("engines", []):
        await engine.dispose()


async def dispatch_outbox(ctx: dict[str, Any]) -> int:
    return await dispatch_pending(ctx["worker_factory"], ctx["subscribers"], limit=BATCH)


class WorkerSettings:
    cron_jobs = [cron(dispatch_outbox, second=set(range(0, 60, 5)), run_at_startup=True)]
    on_startup = startup
    on_shutdown = shutdown
    redis_settings = RedisSettings.from_dsn(get_settings().redis_url)
