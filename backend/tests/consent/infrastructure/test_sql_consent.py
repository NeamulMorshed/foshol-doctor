from uuid import uuid4

import pytest

from fasol_api.consent.application.ports import LedgerEntry
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId

pytestmark = pytest.mark.integration


async def test_the_ledger_records_each_event_once_per_organisation(session_factory):
    org, profile = OrganizationId(uuid4()), ProfileId(uuid4())
    grant = LedgerEntry(EventId(uuid4()), profile, "granted", 1)
    withdraw = LedgerEntry(EventId(uuid4()), profile, "withdrawn", 2)

    async with SqlConsentUnitOfWork(session_factory, org) as uow:
        assert await uow.ledger.add(grant) is True
        assert await uow.ledger.add(grant) is False
        await uow.ledger.add(withdraw)
        assert sorted(await uow.ledger.kinds_for(profile)) == ["granted", "withdrawn"]

    async with SqlConsentUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.ledger.kinds_for(profile) == []
