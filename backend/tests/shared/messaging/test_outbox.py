from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging.events import IntegrationEvent
from fasol_api.shared.messaging.outbox import write_outbox

pytestmark = pytest.mark.integration


def event_for(org: OrganizationId) -> IntegrationEvent:
    return IntegrationEvent(topic="test.outbox", organization_id=org, payload={"n": 1})


async def row_count(worker_factory, org) -> int:
    async with worker_factory() as session:
        result = await session.execute(
            text("SELECT count(*) FROM messaging.outbox WHERE organization_id = :org"),
            {"org": org},
        )
        return result.scalar_one()


async def test_an_outbox_row_commits_with_its_transaction(session_factory, worker_factory):
    org = OrganizationId(uuid4())
    async with org_session(session_factory, org) as session:
        await write_outbox(session, event_for(org))
    assert await row_count(worker_factory, org) == 1


async def test_a_rolled_back_transaction_leaves_no_outbox_row(session_factory, worker_factory):
    org = OrganizationId(uuid4())
    with pytest.raises(RuntimeError, match="roll back"):
        async with org_session(session_factory, org) as session:
            await write_outbox(session, event_for(org))
            raise RuntimeError("roll back")
    assert await row_count(worker_factory, org) == 0


async def test_the_app_role_cannot_write_for_another_organisation(session_factory):
    with pytest.raises(DBAPIError, match="row-level security"):
        async with org_session(session_factory, OrganizationId(uuid4())) as session:
            await write_outbox(session, event_for(OrganizationId(uuid4())))


async def test_the_app_role_cannot_read_the_outbox(app_engine):
    async with app_engine.connect() as conn:
        with pytest.raises(DBAPIError, match="permission denied"):
            await conn.execute(text("SELECT * FROM messaging.outbox"))


async def test_the_outbox_has_forced_row_level_security(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'messaging.outbox'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)
