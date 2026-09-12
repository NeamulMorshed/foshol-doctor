import asyncio
import logging
from collections.abc import Mapping, Sequence
from datetime import timedelta

from sqlalchemy import BigInteger, Integer, String, Uuid, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import OutboxMessage, Subscriber

logger = logging.getLogger(__name__)

# A failing message waits longer after each attempt. The failure after the last delay
# dead-letters it, about 42 minutes after the first, so one bad message never stalls
# delivery for everyone behind it.
RETRY_DELAYS = (
    timedelta(seconds=30),
    timedelta(minutes=2),
    timedelta(minutes=8),
    timedelta(minutes=32),
)
MAX_ATTEMPTS = len(RETRY_DELAYS) + 1
# A subscriber that hangs counts as a failure too. Well under arq's 300 s job timeout,
# so the hang is recorded before the job itself is cancelled.
MESSAGE_TIMEOUT = timedelta(seconds=60)
_ERROR_LIMIT = 2000

_NEXT = text(
    "SELECT id, organization_id, topic, payload, attempts FROM messaging.outbox "
    "WHERE dispatched_at IS NULL AND dead_lettered_at IS NULL "
    "AND (next_attempt_at IS NULL OR next_attempt_at <= now()) "
    "ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED"
).columns(id=BigInteger, organization_id=Uuid, topic=String, payload=JSONB, attempts=Integer)
_MARK = text("UPDATE messaging.outbox SET dispatched_at = now() WHERE id = :id")
_RETRY = text(
    "UPDATE messaging.outbox SET attempts = :attempts, last_error = :error, "
    "next_attempt_at = now() + make_interval(secs => :seconds) WHERE id = :id"
)
_DEAD_LETTER = text(
    "UPDATE messaging.outbox SET attempts = :attempts, last_error = :error, "
    "next_attempt_at = NULL, dead_lettered_at = now() WHERE id = :id"
)
_REQUEUE = text(
    "UPDATE messaging.outbox SET attempts = 0, next_attempt_at = NULL, dead_lettered_at = NULL "
    "WHERE dead_lettered_at IS NOT NULL "
    "AND (CAST(:ids AS bigint[]) IS NULL OR id = ANY(CAST(:ids AS bigint[])))"
)


async def dispatch_pending(
    factory: async_sessionmaker[AsyncSession],
    subscribers: Mapping[str, Sequence[Subscriber]],
    *,
    limit: int | None = None,
) -> int:
    """Deliver pending outbox messages in id order, one transaction per message.

    Runs as the fasol_worker role, which sees every organisation's rows. Delivery is at
    least once, so subscribers are idempotent on OutboxMessage.id. A subscriber that
    raises, or runs past MESSAGE_TIMEOUT, doesn't stop the pass: its message records
    the error and waits out a RETRY_DELAYS step, behind newer messages. The last failure
    dead-letters it and logs an error; `fasol-outbox-requeue` puts it back.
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
            # Subscribers write in their own sessions, so this transaction holds only the
            # row lock: the failure is recorded as the lock is released, and no other pass
            # can take the message in between.
            try:
                async with asyncio.timeout(MESSAGE_TIMEOUT.total_seconds()):
                    for subscriber in subscribers.get(message.topic, ()):
                        await subscriber(message)
            except Exception as error:  # noqa: BLE001 -- every subscriber failure is recorded
                await _record_failure(session, message, row.attempts + 1, error)
            else:
                await session.execute(_MARK, {"id": message.id})
        processed += 1
    return processed


async def _record_failure(
    session: AsyncSession, message: OutboxMessage, attempts: int, error: Exception
) -> None:
    # A timeout carries no message of its own, so the class name stands alone.
    detail = (f"{type(error).__name__}: {error}" if str(error) else type(error).__name__)[
        :_ERROR_LIMIT
    ]
    params = {"id": message.id, "attempts": attempts, "error": detail}
    if attempts >= MAX_ATTEMPTS:
        await session.execute(_DEAD_LETTER, params)
        logger.error(
            "outbox message %s (%s) dead-lettered after %s attempts: %s",
            message.id,
            message.topic,
            attempts,
            detail,
        )
        return
    delay = RETRY_DELAYS[attempts - 1]
    await session.execute(_RETRY, {**params, "seconds": delay.total_seconds()})
    logger.warning(
        "outbox message %s (%s) failed attempt %s, retrying in %s",
        message.id,
        message.topic,
        attempts,
        delay,
        exc_info=error,
    )


async def requeue_dead_letters(
    factory: async_sessionmaker[AsyncSession], ids: Sequence[int] | None
) -> int:
    """Give dead-lettered messages a fresh set of attempts: the given ids, or every one.

    last_error stays, so the reason a message died is still there after it's requeued.
    Ids that aren't dead-lettered are left alone.
    """
    async with factory() as session, session.begin():
        result = await session.execute(_REQUEUE, {"ids": None if ids is None else list(ids)})
    return result.rowcount
