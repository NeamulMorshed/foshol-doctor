from uuid import uuid4

import pytest

from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED
from fasol_api.consent.application.record_consent_event import RecordConsentEvent
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import OutboxMessage


class FakeLedger:
    def __init__(self) -> None:
        self.entries = {}

    async def add(self, entry):
        if entry.event_id in self.entries:
            return False
        self.entries[entry.event_id] = entry
        return True

    async def kinds_for(self, profile_id):
        return [e.kind for e in self.entries.values() if e.profile_id == profile_id]


class FakeConsentUnitOfWork:
    """Also its own factory: calling it records the organisation it was opened for."""

    def __init__(self) -> None:
        self.ledger = FakeLedger()
        self.published = []
        self.opened_for = []

    def __call__(self, organization_id):
        self.opened_for.append(organization_id)
        return self

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return None

    async def publish(self, event):
        self.published.append(event)


@pytest.fixture
def uow() -> FakeConsentUnitOfWork:
    return FakeConsentUnitOfWork()


@pytest.fixture
def record(uow) -> RecordConsentEvent:
    return RecordConsentEvent(uow_factory=uow)


@pytest.fixture
def org() -> OrganizationId:
    return OrganizationId(uuid4())


@pytest.fixture
def accepted(org):
    """An outbox message for an accepted case event of the given wire type."""
    counter = iter(range(1, 1_000))

    def make(event_type: str, profile_id, event_id=None) -> OutboxMessage:
        n = next(counter)
        return OutboxMessage(
            id=n,
            topic=EVENT_ACCEPTED,
            organization_id=org,
            payload={
                "event_id": str(event_id or uuid4()),
                "case_id": str(profile_id),
                "profile_id": str(profile_id),
                "device_id": str(uuid4()),
                "type": event_type,
                "server_seq": n,
            },
        )

    return make
