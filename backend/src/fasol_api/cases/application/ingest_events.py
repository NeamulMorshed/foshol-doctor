from collections.abc import Sequence
from dataclasses import dataclass, field
from typing import Literal

from fasol_api.cases.application.ports import ProfileAccess, UnitOfWork, UnitOfWorkFactory
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import EventId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.events import IntegrationEvent

EVENT_ACCEPTED = "cases.event_accepted"

RejectReason = Literal["conflict", "seq_conflict", "forbidden", "profile_claimed", "invalid"]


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

    def __init__(self, uow_factory: UnitOfWorkFactory, profiles: ProfileAccess) -> None:
        self._uow_factory = uow_factory
        self._profiles = profiles

    async def __call__(
        self, principal: DeviceContext, events: Sequence[CaseEventRecord]
    ) -> IngestResult:
        result = IngestResult()
        allowed = await self._allowed_profiles(principal, events)
        async with self._uow_factory(principal.organization_id) as uow:
            await uow.lock_organisation()
            for event in events:
                await _ingest_one(uow, principal, event, allowed, result)
        return result

    async def _allowed_profiles(
        self, principal: DeviceContext, events: Sequence[CaseEventRecord]
    ) -> set[ProfileId]:
        # Claims commit in identity's own transaction; a claim that outlives a failed
        # ingest is harmless, because the same device retries the same profile.
        checked: set[ProfileId] = set()
        allowed: set[ProfileId] = set()
        for event in events:
            if event.pushed_by(principal) and event.profile_id not in checked:
                checked.add(event.profile_id)
                if await self._profiles.claim_or_verify(principal, event.profile_id):
                    allowed.add(event.profile_id)
        return allowed


async def _ingest_one(
    uow: UnitOfWork,
    principal: DeviceContext,
    event: CaseEventRecord,
    allowed: set[ProfileId],
    result: IngestResult,
) -> None:
    if not event.pushed_by(principal):
        result.rejected.append(RejectedEvent(event.event_id, "forbidden"))
        return

    if event.profile_id not in allowed:
        # Another device claimed this profile first. That's transient: Phase 2 handover
        # moves the claim, so the device keeps the event and pushes it again later.
        result.rejected.append(RejectedEvent(event.event_id, "profile_claimed", retryable=True))
        return

    if not event.is_well_formed():
        result.rejected.append(RejectedEvent(event.event_id, "invalid"))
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
