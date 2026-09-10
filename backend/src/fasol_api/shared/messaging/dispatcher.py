from collections.abc import Mapping, Sequence

from sqlalchemy import BigInteger, String, Uuid, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import OutboxMessage, Subscriber

_NEXT = text(
    "SELECT id, organization_id, topic, payload FROM messaging.outbox "
    "WHERE dispatched_at IS NULL ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED"
).columns(id=BigInteger, organization_id=Uuid, topic=String, payload=JSONB)
_MARK = text("UPDATE messaging.outbox SET dispatched_at = now() WHERE id = :id")


async def dispatch_pending(
    factory: async_sessionmaker[AsyncSession],
    subscribers: Mapping[str, Sequence[Subscriber]],
    *,
    limit: int | None = None,
) -> int:
    """Deliver pending outbox messages in id order, one transaction per message.

    Runs as the fasol_worker role, which sees every organisation's rows. Delivery is at
    least once: a subscriber that raises rolls its message back to pending and the error
    reaches the caller. Subscribers are therefore idempotent on OutboxMessage.id.
    """
    processed = 0
    while limit is None or processed < limit:
        async with factory() as session, session.begin():
            row = (await session.execute(_NEXT)).one_or_none()
            if row is None:
                break
            message = OutboxMessage(
                id=row.id,
                topic=row.topic,
                organization_id=OrganizationId(row.organization_id),
                payload=row.payload,
            )
            for subscriber in subscribers.get(message.topic, ()):
                await subscriber(message)
            await session.execute(_MARK, {"id": message.id})
        processed += 1
    return processed
