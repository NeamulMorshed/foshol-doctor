from dataclasses import replace
from datetime import UTC, datetime
from uuid import uuid4

import pytest

from fasol_api.cases.application.pull_events import PullEvents
from fasol_api.shared.domain.ids import DeviceId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext

NOW = datetime(2026, 9, 28, 8, tzinfo=UTC)


@pytest.fixture
def pull(uow, profiles) -> PullEvents:
    return PullEvents(uow_factory=uow, profiles=profiles, clock=lambda: NOW)


@pytest.fixture
def other_device(principal) -> DeviceContext:
    return DeviceContext(device_id=DeviceId(uuid4()), organization_id=principal.organization_id)


async def pushed_for(ingest, principal, make_record, profile, count):
    records = [replace(make_record(n), profile_id=profile) for n in range(1, count + 1)]
    result = await ingest(principal, records)
    return [a.server_seq for a in result.accepted]


async def test_a_new_owner_gets_the_profiles_events_in_server_seq_order(
    ingest, pull, profiles, principal, other_device, make_record
):
    profile = ProfileId(uuid4())
    seqs = await pushed_for(ingest, principal, make_record, profile, 3)
    profiles.owners[profile] = other_device.device_id  # a handover

    page = await pull(other_device, cursor=0, limit=200)

    assert [e.server_seq for e in page.events] == seqs
    assert (page.next_cursor, page.has_more, page.server_time) == (seqs[-1], False, NOW)


async def test_a_device_never_gets_its_own_events_back(ingest, pull, principal, make_record):
    await pushed_for(ingest, principal, make_record, ProfileId(uuid4()), 2)

    page = await pull(principal, cursor=0, limit=200)

    assert (page.events, page.next_cursor, page.has_more) == ([], 0, False)


async def test_pages_by_limit_and_resumes_after_the_cursor(
    ingest, pull, profiles, principal, other_device, make_record
):
    profile = ProfileId(uuid4())
    seqs = await pushed_for(ingest, principal, make_record, profile, 3)
    profiles.owners[profile] = other_device.device_id

    first = await pull(other_device, cursor=0, limit=2)
    second = await pull(other_device, cursor=first.next_cursor, limit=2)

    assert ([e.server_seq for e in first.events], first.has_more) == (seqs[:2], True)
    assert ([e.server_seq for e in second.events], second.has_more) == (seqs[2:], False)


async def test_a_device_without_profiles_gets_nothing(pull, other_device):
    page = await pull(other_device, cursor=7, limit=200)
    assert (page.events, page.next_cursor) == ([], 7)
