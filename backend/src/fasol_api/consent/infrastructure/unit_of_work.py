from contextlib import AsyncExitStack
from typing import Self

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.consent.infrastructure.sql_consent import SqlConsentLedger
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging.events import IntegrationEvent
from fasol_api.shared.messaging.outbox import write_outbox


class SqlConsentUnitOfWork:
    """One organisation-scoped transaction: ledger rows and their outbox rows commit together."""

    def __init__(
        self, factory: async_sessionmaker[AsyncSession], organization_id: OrganizationId
    ) -> None:
        self._factory = factory
        self._organization_id = organization_id
        self._stack = AsyncExitStack()
        self._session: AsyncSession | None = None

    async def __aenter__(self) -> Self:
        self._session = await self._stack.enter_async_context(
            org_session(self._factory, self._organization_id)
        )
        self.ledger = SqlConsentLedger(self._session, self._organization_id)
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        await self._stack.__aexit__(exc_type, exc, tb)

    async def publish(self, event: IntegrationEvent) -> None:
        await write_outbox(self._session, event)
