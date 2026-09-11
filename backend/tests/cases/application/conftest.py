import pytest

from fasol_api.cases.application.ingest_events import IngestEvents
from fasol_api.cases.application.ports import StoredEvent


class InMemoryCaseEventRepository:
    def __init__(self) -> None:
        self.rows = {}
        self._server_seq = 0

    async def insert(self, event):
        seq_taken = any(
            row.device_id == event.device_id and row.device_seq == event.device_seq
            for row, _ in self.rows.values()
        )
        if event.event_id in self.rows or seq_taken:
            return None
        self._server_seq += 1
        self.rows[event.event_id] = (event, self._server_seq)
        return self._server_seq

    async def find(self, event_id):
        row = self.rows.get(event_id)
        if row is None:
            return None
        return StoredEvent(payload_sha256=row[0].payload_sha256, server_seq=row[1])


class InMemoryUnitOfWork:
    """Also its own factory: calling it records the organisation it was opened for."""

    def __init__(self) -> None:
        self.case_events = InMemoryCaseEventRepository()
        self.published = []
        self.opened_for = []
        self._pending = []

    def __call__(self, organization_id):
        self.opened_for.append(organization_id)
        return self

    async def __aenter__(self):
        self._pending = []
        return self

    async def __aexit__(self, exc_type, exc, tb):
        if exc_type is None:
            self.published.extend(self._pending)

    async def publish(self, event):
        self._pending.append(event)


@pytest.fixture
def uow() -> InMemoryUnitOfWork:
    return InMemoryUnitOfWork()


class FakeProfiles:
    """ProfileAccess: the first device to push a profile owns it."""

    def __init__(self) -> None:
        self.owners = {}

    async def claim_or_verify(self, principal, profile_id):
        return self.owners.setdefault(profile_id, principal.device_id) == principal.device_id

    async def profiles_of(self, principal):
        return [p for p, owner in self.owners.items() if owner == principal.device_id]


@pytest.fixture
def profiles() -> FakeProfiles:
    return FakeProfiles()


@pytest.fixture
def ingest(uow, profiles) -> IngestEvents:
    return IngestEvents(uow_factory=uow, profiles=profiles)
