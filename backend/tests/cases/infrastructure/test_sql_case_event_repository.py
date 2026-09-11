from dataclasses import replace
from uuid import uuid4

import pytest

from fasol_api.cases.infrastructure.sql_case_event_repository import SqlCaseEventRepository
from fasol_api.shared.domain.ids import EventId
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
