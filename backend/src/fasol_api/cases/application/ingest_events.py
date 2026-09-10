from collections.abc import Sequence
from dataclasses import dataclass, field
from typing import Literal

from fasol_api.cases.application.ports import UnitOfWork, UnitOfWorkFactory
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import EventId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.events import IntegrationEvent

EVENT_ACCEPTED = "cases.event_accepted"

RejectReason = Literal["conflict", "seq_conflict", "forbidden"]


@dataclass(frozen=True)
class AcceptedEvent:
    event_id: EventId
    server_seq: int
    duplicate: bool


@dataclass(frozen=True)
class RejectedEvent:
    event_id: EventId
    reason: RejectReason
    retryable: bool = False


@dataclass
class IngestResult:
    accepted: list[AcceptedEvent] = field(default_factory=list)
    rejected: list[RejectedEvent] = field(default_factory=list)


class IngestEvents:
    """Idempotent ingest of device-authored case events (plan §4.3)."""

    def __init__(self, uow_factory: UnitOfWorkFactory) -> None:
        self._uow_factory = uow_factory

    async def __call__(
        self, principal: DeviceContext, events: Sequence[CaseEventRecord]
    ) -> IngestResult:
        result = IngestResult()
        async with self._uow_factory(principal.organization_id) as uow:
            for event in events:
                await _ingest_one(uow, principal, event, result)
        return result


async def _ingest_one(
    uow: UnitOfWork, principal: DeviceContext, event: CaseEventRecord, result: IngestResult
) -> None:
    if not event.pushed_by(principal):
        result.rejected.append(RejectedEvent(event.event_id, "forbidden"))
        return

    server_seq = await uow.case_events.insert(event)
    if server_seq is not None:
        result.accepted.append(AcceptedEvent(event.event_id, server_seq, duplicate=False))
        await uow.publish(_accepted(event, server_seq))
        return

    existing = await uow.case_events.find(event.event_id)
    if existing is None:
        result.rejected.append(RejectedEvent(event.event_id, "seq_conflict"))
    elif existing.payload_sha256 == event.payload_sha256:
        result.accepted.append(AcceptedEvent(event.event_id, existing.server_seq, duplicate=True))
    else:
        result.rejected.append(RejectedEvent(event.event_id, "conflict"))


def _accepted(event: CaseEventRecord, server_seq: int) -> IntegrationEvent:
    return IntegrationEvent(
        topic=EVENT_ACCEPTED,
        organization_id=event.organization_id,
        payload={
            "event_id": str(event.event_id),
            "case_id": str(event.case_id),
            "profile_id": str(event.profile_id),
            "device_id": str(event.device_id),
            "type": event.type,
            "server_seq": server_seq,
        },
    )
