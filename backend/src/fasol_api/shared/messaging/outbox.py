import json

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.shared.messaging.events import IntegrationEvent

_INSERT = text(
    "INSERT INTO messaging.outbox (organization_id, topic, payload) "
    "VALUES (:organization_id, :topic, CAST(:payload AS jsonb))"
)


async def write_outbox(session: AsyncSession, event: IntegrationEvent) -> None:
    # Call inside the transaction that caused the event, so both commit or neither does.
    await session.execute(
        _INSERT,
        {
            "organization_id": event.organization_id,
            "topic": event.topic,
            "payload": json.dumps(event.payload),
        },
    )
