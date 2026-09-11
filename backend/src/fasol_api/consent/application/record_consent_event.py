from uuid import UUID

from fasol_api.consent.application.ports import ConsentUnitOfWorkFactory, LedgerEntry
from fasol_api.consent.domain.status import CONSENT_TYPES
from fasol_api.shared.domain.ids import EventId, ProfileId
from fasol_api.shared.messaging.events import IntegrationEvent, OutboxMessage

CONSENT_WITHDRAWN = "consent.withdrawn"


class RecordConsentEvent:
    """Subscribes to cases.event_accepted and keeps the consent ledger (plan §6.2).

    Idempotent on the event id, because outbox delivery is at least once. Publishes
    consent.withdrawn once per profile: media, rollups and the dataset registry subscribe
    to it (Phases 2-3).
    """

    def __init__(self, *, uow_factory: ConsentUnitOfWorkFactory) -> None:
        self._uow_factory = uow_factory

    async def __call__(self, message: OutboxMessage) -> None:
        kind = CONSENT_TYPES.get(message.payload["type"])
        if kind is None:
            return
        profile_id = ProfileId(UUID(message.payload["profile_id"]))
        entry = LedgerEntry(
            event_id=EventId(UUID(message.payload["event_id"])),
            profile_id=profile_id,
            kind=kind,
            server_seq=message.payload["server_seq"],
        )
        async with self._uow_factory(message.organization_id) as uow:
            already_withdrawn = "withdrawn" in await uow.ledger.kinds_for(profile_id)
            added = await uow.ledger.add(entry)
            if added and kind == "withdrawn" and not already_withdrawn:
                await uow.publish(
                    IntegrationEvent(
                        topic=CONSENT_WITHDRAWN,
                        organization_id=message.organization_id,
                        payload={"profile_id": str(profile_id)},
                    )
                )
