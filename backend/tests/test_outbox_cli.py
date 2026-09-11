import asyncio
from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.outbox_cli import main
from fasol_api.shared.infrastructure.settings import Settings
from fasol_api.shared.messaging.dispatcher import dispatch_pending

pytestmark = pytest.mark.integration


def _sql(statement: str, **params):
    async def run():
        # The owner role sets up and inspects rows directly; the CLI runs as fasol_worker.
        engine = create_async_engine(Settings(_env_file=None).migration_database_url)
        try:
            async with engine.begin() as conn:
                return (await conn.execute(text(statement), params)).all()
        finally:
            await engine.dispose()

    return asyncio.run(run())


def _dead_letter(topic: str) -> int:
    [(row_id,)] = _sql(
        "INSERT INTO messaging.outbox "
        "(organization_id, topic, payload, attempts, last_error, dead_lettered_at) "
        "VALUES (:org, :topic, '{}'::jsonb, 5, 'RuntimeError: down', now()) RETURNING id",
        org=uuid4(),
        topic=topic,
    )
    return row_id


def _waiting(topic: str) -> int:
    [(row_id,)] = _sql(
        "INSERT INTO messaging.outbox "
        "(organization_id, topic, payload, attempts, last_error, next_attempt_at) "
        "VALUES (:org, :topic, '{}'::jsonb, 2, 'RuntimeError: down', now() + interval '1 hour') "
        "RETURNING id",
        org=uuid4(),
        topic=topic,
    )
    return row_id


def _row(row_id: int):
    [row] = _sql(
        "SELECT attempts, next_attempt_at, dead_lettered_at, dispatched_at "
        "FROM messaging.outbox WHERE id = :id",
        id=row_id,
    )
    return row


def _deliver(topic: str) -> list[int]:
    delivered: list[int] = []

    async def record(message) -> None:
        delivered.append(message.id)

    async def run():
        engine = create_async_engine(Settings(_env_file=None).worker_database_url)
        try:
            factory = async_sessionmaker(engine, expire_on_commit=False)
            await dispatch_pending(factory, {topic: [record]})
        finally:
            await engine.dispose()

    asyncio.run(run())
    return delivered


def test_requeue_by_id_puts_a_dead_letter_back_in_line(capsys):
    topic = f"test.t{uuid4().hex}"
    row_id = _dead_letter(topic)

    main(["--id", str(row_id)])

    assert capsys.readouterr().out.strip() == "1"
    row = _row(row_id)
    assert (row.attempts, row.next_attempt_at, row.dead_lettered_at) == (0, None, None)
    assert _deliver(topic) == [row_id]


def test_requeue_leaves_a_message_that_is_not_dead_lettered_alone(capsys):
    row_id = _waiting(f"test.t{uuid4().hex}")

    main(["--id", str(row_id)])

    assert capsys.readouterr().out.strip() == "0"
    row = _row(row_id)
    assert row.attempts == 2
    assert row.next_attempt_at is not None


def test_requeue_all_dead_puts_every_dead_letter_back(capsys):
    ids = [_dead_letter(f"test.t{uuid4().hex}") for _ in range(2)]

    main(["--all-dead"])

    # Other tests' dead letters in the same database are requeued too.
    assert int(capsys.readouterr().out.strip()) >= 2
    assert all(_row(row_id).dead_lettered_at is None for row_id in ids)


def test_requeue_needs_ids_or_all_dead():
    with pytest.raises(SystemExit):
        main([])
