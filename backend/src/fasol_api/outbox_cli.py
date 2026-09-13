import argparse
import asyncio
from collections.abc import Sequence

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.shared.infrastructure.settings import get_settings
from fasol_api.shared.messaging.dispatcher import requeue_dead_letters


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        prog="fasol-outbox-requeue",
        description="Put dead-lettered outbox messages back in line for delivery.",
    )
    which = parser.add_mutually_exclusive_group(required=True)
    which.add_argument("--id", type=int, action="append", dest="ids", metavar="ID")
    which.add_argument("--all-dead", action="store_true")
    args = parser.parse_args(argv)
    # stdout carries the count only, so scripts can check it.
    print(asyncio.run(_requeue(None if args.all_dead else args.ids)))


async def _requeue(ids: Sequence[int] | None) -> int:
    # Runs as fasol_worker, the role that owns delivery (amendment-01 rev 2 §4.3).
    engine = create_async_engine(get_settings().worker_database_url)
    try:
        return await requeue_dead_letters(async_sessionmaker(engine, expire_on_commit=False), ids)
    finally:
        await engine.dispose()
