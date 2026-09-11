from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import IntegrationEvent

pytestmark = pytest.mark.integration


async def test_published_events_commit_to_the_outbox_with_the_ledger(
    session_factory, worker_factory
):
    org, marker = OrganizationId(uuid4()), str(uuid4())

    async with SqlConsentUnitOfWork(session_factory, org) as uow:
        await uow.publish(
            IntegrationEvent(
                topic="consent.withdrawn", organization_id=org, payload={"profile_id": marker}
            )
        )

    async with worker_factory() as session:
        count = (
            await session.execute(
                text(
                    "SELECT count(*) FROM messaging.outbox "
                    "WHERE topic = 'consent.withdrawn' AND payload->>'profile_id' = :marker"
                ),
                {"marker": marker},
            )
        ).scalar_one()
    assert count == 1
