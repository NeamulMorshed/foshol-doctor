from collections.abc import Callable, Sequence
from dataclasses import dataclass
from typing import Protocol, Self, runtime_checkable

from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.events import IntegrationEvent


@dataclass(frozen=True)
class StoredEvent:
    payload_sha256: str
    server_seq: int


@runtime_checkable
class CaseEventRepository(Protocol):
    async def insert(self, event: CaseEventRecord) -> int | None:
        """Store the event and return its server_seq.

        Returns None when its event_id or its (device_id, device_seq) pair is already taken.
        """
        ...

    async def find(self, event_id: EventId) -> StoredEvent | None: ...


@runtime_checkable
class UnitOfWork(Protocol):
    """One transaction for one organisation. Events published inside it commit with it."""

    case_events: CaseEventRepository

    async def publish(self, event: IntegrationEvent) -> None: ...

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


UnitOfWorkFactory = Callable[[OrganizationId], UnitOfWork]


class ProfileAccess(Protocol):
    """device_profiles membership (plan §4.3). identity implements it; main wires it."""

    async def claim_or_verify(self, principal: DeviceContext, profile_id: ProfileId) -> bool: ...

    async def profiles_of(self, principal: DeviceContext) -> Sequence[ProfileId]: ...
