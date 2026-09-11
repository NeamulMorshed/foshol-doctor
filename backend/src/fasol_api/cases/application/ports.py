from collections.abc import Callable, Sequence
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol, Self, runtime_checkable

from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.events import IntegrationEvent


@dataclass(frozen=True)
class StoredEvent:
    payload_sha256: str
    server_seq: int


@dataclass(frozen=True)
class PulledRecord:
    record: CaseEventRecord
    server_seq: int
    received_at: datetime


@runtime_checkable
class CaseEventRepository(Protocol):
    async def insert(self, event: CaseEventRecord) -> int | None:
        """Store the event and return its server_seq.

        Returns None when its event_id or its (device_id, device_seq) pair is already taken.
        """
        ...

    async def find(self, event_id: EventId) -> StoredEvent | None: ...

    async def page(
        self,
        *,
        after: int,
        profile_ids: Sequence[ProfileId],
        exclude_device: DeviceId,
        limit: int,
    ) -> list[PulledRecord]:
        """These profiles' events with server_seq > after, not written by exclude_device,
        in server_seq order."""
        ...


@runtime_checkable
class UnitOfWork(Protocol):
    """One transaction for one organisation. Events published inside it commit with it."""

    case_events: CaseEventRepository

    async def publish(self, event: IntegrationEvent) -> None: ...

    async def lock_organisation(self) -> None:
        """Hold the organisation's write lock until commit, so server_seq values commit in
        order and a pull cursor is a safe high-water mark (decision P1a-5). Every writer of
        case events takes it, server-authored ones included (Phase 2)."""
        ...

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


UnitOfWorkFactory = Callable[[OrganizationId], UnitOfWork]


class ProfileAccess(Protocol):
    """device_profiles membership (plan §4.3). identity implements it; main wires it."""

    async def claim_or_verify(self, principal: DeviceContext, profile_id: ProfileId) -> bool: ...

    async def profiles_of(self, principal: DeviceContext) -> Sequence[ProfileId]: ...
