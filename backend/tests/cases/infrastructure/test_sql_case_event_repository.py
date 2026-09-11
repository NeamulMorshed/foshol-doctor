from dataclasses import replace
from uuid import uuid4

import pytest

from fasol_api.cases.infrastructure.sql_case_event_repository import SqlCaseEventRepository
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.shared.domain.ids import DeviceId, EventId, ProfileId
from fasol_api.shared.infrastructure.db import org_session

pytestmark = pytest.mark.integration


async def test_insert_assigns_increasing_server_seq_and_find_reads_it_back(
    session_factory, principal, make_record
):
    first, second = make_record(1), make_record(2)
    async with org_session(session_factory, principal.organization_id) as session:
        repo = SqlCaseEventRepository(session)
        seq1 = await repo.insert(first)
        seq2 = await repo.insert(second)
        stored = await repo.find(first.event_id)
    assert seq1 < seq2
    assert (stored.payload_sha256, stored.server_seq) == (first.payload_sha256, seq1)


async def test_insert_returns_none_when_the_event_id_or_device_seq_is_taken(
    session_factory, principal, make_record
):
    event = make_record(1)
    async with org_session(session_factory, principal.organization_id) as session:
        repo = SqlCaseEventRepository(session)
        await repo.insert(event)
        assert await repo.insert(replace(event, payload_sha256="b" * 64)) is None
        assert await repo.insert(make_record(1)) is None


async def test_find_returns_none_for_an_unknown_event(session_factory, principal):
    async with org_session(session_factory, principal.organization_id) as session:
        assert await SqlCaseEventRepository(session).find(EventId(uuid4())) is None


async def test_page_returns_one_profiles_events_from_other_devices_in_order(
    session_factory, principal, make_record
):
    profile, other_profile = ProfileId(uuid4()), ProfileId(uuid4())
    other_device = DeviceId(uuid4())
    wanted = [replace(make_record(n), profile_id=profile) for n in (1, 2)]
    unwanted = [
        replace(make_record(3), profile_id=other_profile),
        replace(make_record(1, device=other_device), profile_id=profile),
    ]
    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        seqs = [await uow.case_events.insert(r) for r in [*wanted, *unwanted]]

    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        page = await uow.case_events.page(
            after=seqs[0] - 1, profile_ids=[profile], exclude_device=other_device, limit=10
        )

    assert [p.record.event_id for p in page] == [r.event_id for r in wanted]
    assert [p.server_seq for p in page] == seqs[:2]
    assert page[0].record.payload == {"crop_id": "rice"}
    assert page[0].received_at.tzinfo is not None
