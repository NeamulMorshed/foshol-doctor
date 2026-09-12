import asyncio
import logging
from datetime import timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging import dispatcher
from fasol_api.shared.messaging.dispatcher import dispatch_pending
from fasol_api.shared.messaging.events import IntegrationEvent
from fasol_api.shared.messaging.outbox import write_outbox

pytestmark = pytest.mark.integration


@pytest.fixture
def topic() -> str:
    # A fresh topic per test, so rows left by other tests never reach these subscribers.
    return f"test.t{uuid4().hex}"


async def publish(session_factory, org, topic, count):
    async with org_session(session_factory, org) as session:
        for n in range(count):
            await write_outbox(
                session, IntegrationEvent(topic=topic, organization_id=org, payload={"n": n})
            )


async def outbox_row(worker_factory, topic):
    async with worker_factory() as session:
        return (
            await session.execute(
                text(
                    "SELECT attempts, last_error, dispatched_at, dead_lettered_at, "
                    "next_attempt_at - now() AS wait FROM messaging.outbox WHERE topic = :topic"
                ),
                {"topic": topic},
            )
        ).one()


async def make_due(worker_factory, topic):
    # Moves the retry time into the past instead of sleeping through the backoff.
    async with worker_factory() as session, session.begin():
        await session.execute(
            text(
                "UPDATE messaging.outbox SET next_attempt_at = now() - interval '1 second' "
                "WHERE topic = :topic AND next_attempt_at IS NOT NULL"
            ),
            {"topic": topic},
        )


class Recorder:
    def __init__(self) -> None:
        self.messages = []

    async def __call__(self, message) -> None:
        self.messages.append(message)


async def failing(message) -> None:
    raise RuntimeError("subscriber down")


async def test_each_message_is_delivered_once_in_order(session_factory, worker_factory, topic):
    org = OrganizationId(uuid4())
    await publish(session_factory, org, topic, 2)
    recorder = Recorder()

    await dispatch_pending(worker_factory, {topic: [recorder]})
    await dispatch_pending(worker_factory, {topic: [recorder]})

    assert [m.payload["n"] for m in recorder.messages] == [0, 1]
    assert recorder.messages[0].id < recorder.messages[1].id
    assert {m.organization_id for m in recorder.messages} == {org}


async def test_a_failing_message_does_not_hold_up_the_messages_behind_it(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 2)
    recorder = Recorder()

    async def fails_on_the_first(message) -> None:
        if message.payload["n"] == 0:
            raise RuntimeError("poison")
        await recorder(message)

    await dispatch_pending(worker_factory, {topic: [fails_on_the_first]})

    assert [m.payload["n"] for m in recorder.messages] == [1]


async def test_a_subscriber_that_hangs_is_timed_out_and_counted_as_a_failure(
    session_factory, worker_factory, topic, monkeypatch
):
    monkeypatch.setattr(dispatcher, "MESSAGE_TIMEOUT", timedelta(milliseconds=50))
    await publish(session_factory, OrganizationId(uuid4()), topic, 2)
    recorder = Recorder()

    async def hangs_on_the_first(message) -> None:
        if message.payload["n"] == 0:
            await asyncio.sleep(3600)
        await recorder(message)

    # The guard fails the test instead of hanging it if the dispatcher never times out.
    await asyncio.wait_for(dispatch_pending(worker_factory, {topic: [hangs_on_the_first]}), 5)

    assert [m.payload["n"] for m in recorder.messages] == [1]
    async with worker_factory() as session:
        attempts, error = (
            await session.execute(
                text(
                    "SELECT attempts, last_error FROM messaging.outbox "
                    "WHERE topic = :topic AND payload->>'n' = '0'"
                ),
                {"topic": topic},
            )
        ).one()
    assert attempts == 1
    assert error.startswith("TimeoutError")


async def test_a_failure_records_the_attempt_and_the_error(session_factory, worker_factory, topic):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)

    await dispatch_pending(worker_factory, {topic: [failing]})

    row = await outbox_row(worker_factory, topic)
    assert row.attempts == 1
    assert "subscriber down" in row.last_error
    assert row.dispatched_at is None
    assert row.dead_lettered_at is None


async def test_a_failed_message_is_not_retried_before_its_retry_time(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)
    await dispatch_pending(worker_factory, {topic: [failing]})
    recorder = Recorder()

    await dispatch_pending(worker_factory, {topic: [recorder]})

    assert recorder.messages == []
    assert (await outbox_row(worker_factory, topic)).wait > timedelta(0)


async def test_each_retry_waits_longer_than_the_last(session_factory, worker_factory, topic):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)
    await dispatch_pending(worker_factory, {topic: [failing]})
    first_wait = (await outbox_row(worker_factory, topic)).wait
    await make_due(worker_factory, topic)

    await dispatch_pending(worker_factory, {topic: [failing]})

    assert (await outbox_row(worker_factory, topic)).wait > first_wait


async def test_a_retried_message_that_succeeds_is_marked_dispatched(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)
    await dispatch_pending(worker_factory, {topic: [failing]})
    await make_due(worker_factory, topic)
    recorder = Recorder()

    await dispatch_pending(worker_factory, {topic: [recorder]})
    await dispatch_pending(worker_factory, {topic: [recorder]})

    assert len(recorder.messages) == 1
    assert (await outbox_row(worker_factory, topic)).dispatched_at is not None


async def test_the_fifth_failure_dead_letters_the_message_for_good(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)
    for _ in range(4):
        await dispatch_pending(worker_factory, {topic: [failing]})
        await make_due(worker_factory, topic)
    assert (await outbox_row(worker_factory, topic)).dead_lettered_at is None

    await dispatch_pending(worker_factory, {topic: [failing]})
    await make_due(worker_factory, topic)
    recorder = Recorder()
    await dispatch_pending(worker_factory, {topic: [recorder]})

    row = await outbox_row(worker_factory, topic)
    assert row.attempts == 5
    assert row.dead_lettered_at is not None
    assert recorder.messages == []


async def test_only_the_dead_letter_is_logged_as_an_error(
    session_factory, worker_factory, topic, caplog
):
    caplog.set_level(logging.INFO)
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)

    for _ in range(5):
        await dispatch_pending(worker_factory, {topic: [failing]})
        await make_due(worker_factory, topic)

    errors = [r for r in caplog.records if r.levelno >= logging.ERROR and topic in r.getMessage()]
    assert len(errors) == 1


async def test_the_worker_delivers_for_every_organisation(session_factory, worker_factory, topic):
    orgs = [OrganizationId(uuid4()), OrganizationId(uuid4())]
    for org in orgs:
        await publish(session_factory, org, topic, 1)
    recorder = Recorder()

    await dispatch_pending(worker_factory, {topic: [recorder]})

    assert {m.organization_id for m in recorder.messages} == set(orgs)


async def test_a_message_without_subscribers_is_marked_dispatched(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)

    await dispatch_pending(worker_factory, {})

    async with worker_factory() as session:
        pending = (
            await session.execute(
                text(
                    "SELECT count(*) FROM messaging.outbox "
                    "WHERE topic = :topic AND dispatched_at IS NULL"
                ),
                {"topic": topic},
            )
        ).scalar_one()
    assert pending == 0
