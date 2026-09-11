from collections.abc import Callable
from dataclasses import dataclass
from typing import Protocol, Self

from fasol_api.consent.domain.status import ConsentKind
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId
from fasol_api.shared.messaging.events import IntegrationEvent


@dataclass(frozen=True)
class LedgerEntry:
    event_id: EventId
    profile_id: ProfileId
    kind: ConsentKind
    server_seq: int


class ConsentLedger(Protocol):
    async def add(self, entry: LedgerEntry) -> bool:
        """False when this event is already recorded: delivery is at least once."""
        ...

    async def kinds_for(self, profile_id: ProfileId) -> list[ConsentKind]: ...


class ConsentUnitOfWork(Protocol):
    """One transaction for one organisation. Events published inside it commit with it."""

    ledger: ConsentLedger

    async def publish(self, event: IntegrationEvent) -> None: ...

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


ConsentUnitOfWorkFactory = Callable[[OrganizationId], ConsentUnitOfWork]
