from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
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


class Recorder:
    def __init__(self) -> None:
        self.messages = []

    async def __call__(self, message) -> None:
        self.messages.append(message)


async def test_each_message_is_delivered_once_in_order(session_factory, worker_factory, topic):
    org = OrganizationId(uuid4())
    await publish(session_factory, org, topic, 2)
    recorder = Recorder()

    await dispatch_pending(worker_factory, {topic: [recorder]})
    await dispatch_pending(worker_factory, {topic: [recorder]})

    assert [m.payload["n"] for m in recorder.messages] == [0, 1]
    assert recorder.messages[0].id < recorder.messages[1].id
    assert {m.organization_id for m in recorder.messages} == {org}


async def test_a_failing_subscriber_leaves_the_message_pending_for_redelivery(
    session_factory, worker_factory, topic
):
    await publish(session_factory, OrganizationId(uuid4()), topic, 1)

    async def down(message) -> None:
        raise RuntimeError("subscriber down")

    with pytest.raises(RuntimeError, match="subscriber down"):
        await dispatch_pending(worker_factory, {topic: [down]})

    recorder = Recorder()
    await dispatch_pending(worker_factory, {topic: [recorder]})
    assert len(recorder.messages) == 1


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
