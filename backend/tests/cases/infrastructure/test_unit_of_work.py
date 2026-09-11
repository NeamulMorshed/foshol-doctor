from dataclasses import replace
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED, IngestEvents
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging.events import IntegrationEvent

pytestmark = pytest.mark.integration


class _AlwaysProfiles:
    """ProfileAccess stub: these tests exercise SqlUnitOfWork, not profile membership."""

    async def claim_or_verify(self, principal, profile_id):
        return True

    async def profiles_of(self, principal):
        return []


@pytest.fixture
def ingest(session_factory) -> IngestEvents:
    return IngestEvents(
        uow_factory=lambda org: SqlUnitOfWork(session_factory, org), profiles=_AlwaysProfiles()
    )


async def outbox_rows(worker_factory, org):
    async with worker_factory() as session:
        result = await session.execute(
            text(
                "SELECT topic, (payload->>'server_seq')::bigint AS server_seq "
                "FROM messaging.outbox WHERE organization_id = :org ORDER BY id"
            ),
            {"org": org},
        )
        return result.all()


async def case_event_count(session_factory, org):
    async with org_session(session_factory, org) as session:
        return (await session.execute(text("SELECT count(*) FROM cases.case_events"))).scalar_one()


async def test_new_events_are_accepted_with_increasing_server_seq(ingest, principal, make_record):
    result = await ingest(principal, [make_record(1), make_record(2)])
    assert not result.rejected
    assert [a.duplicate for a in result.accepted] == [False, False]
    assert result.accepted[0].server_seq < result.accepted[1].server_seq


async def test_repushing_the_same_event_is_idempotent(ingest, principal, make_record):
    event = make_record(1)
    first = await ingest(principal, [event])
    second = await ingest(principal, [event])
    assert second.accepted[0].duplicate is True
    assert second.accepted[0].server_seq == first.accepted[0].server_seq


async def test_same_id_with_a_different_payload_is_a_permanent_conflict(
    ingest, principal, make_record
):
    event = make_record(1)
    await ingest(principal, [event])
    result = await ingest(principal, [replace(event, payload_sha256="b" * 64)])
    assert (result.rejected[0].reason, result.rejected[0].retryable) == ("conflict", False)


async def test_reusing_a_device_seq_is_rejected(ingest, principal, make_record):
    await ingest(principal, [make_record(1)])
    result = await ingest(principal, [make_record(1)])
    assert result.rejected[0].reason == "seq_conflict"


async def test_event_for_another_organisation_is_forbidden(ingest, principal, make_record):
    result = await ingest(principal, [make_record(1, org=OrganizationId(uuid4()))])
    assert result.rejected[0].reason == "forbidden"


async def test_row_level_security_hides_other_organisations(
    ingest, session_factory, principal, make_record
):
    await ingest(principal, [make_record(1)])
    assert await case_event_count(session_factory, OrganizationId(uuid4())) == 0


async def test_accepted_events_and_their_outbox_rows_commit_together(
    ingest, worker_factory, principal, make_record
):
    result = await ingest(principal, [make_record(1), make_record(2)])
    rows = await outbox_rows(worker_factory, principal.organization_id)
    assert [row.topic for row in rows] == [EVENT_ACCEPTED, EVENT_ACCEPTED]
    assert [row.server_seq for row in rows] == [a.server_seq for a in result.accepted]


async def test_a_failed_unit_of_work_keeps_neither_events_nor_outbox_rows(
    session_factory, worker_factory, principal, make_record
):
    with pytest.raises(RuntimeError, match="boom"):
        async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
            await uow.case_events.insert(make_record(1))
            await uow.publish(
                IntegrationEvent(
                    topic=EVENT_ACCEPTED, organization_id=principal.organization_id, payload={}
                )
            )
            raise RuntimeError("boom")
    assert await case_event_count(session_factory, principal.organization_id) == 0
    assert await outbox_rows(worker_factory, principal.organization_id) == []


async def test_the_ingest_lock_blocks_a_second_writer_in_the_same_organisation(
    session_factory, principal
):
    org = str(principal.organization_id)
    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        await uow.lock_organisation()
        async with session_factory() as other, other.begin():
            acquired = (
                await other.execute(
                    text("SELECT pg_try_advisory_xact_lock(hashtextextended(:org, 0))"),
                    {"org": org},
                )
            ).scalar_one()
    assert acquired is False
