from contextlib import AsyncExitStack
from typing import Self

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.cases.infrastructure.sql_case_event_repository import SqlCaseEventRepository
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging.events import IntegrationEvent
from fasol_api.shared.messaging.outbox import write_outbox


class SqlUnitOfWork:
    """One organisation-scoped transaction: case events and their outbox rows commit together."""

    def __init__(
        self, factory: async_sessionmaker[AsyncSession], organization_id: OrganizationId
    ) -> None:
        self._factory = factory
        self._organization_id = organization_id
        self._stack = AsyncExitStack()
        self._session: AsyncSession | None = None
        self.case_events: SqlCaseEventRepository | None = None

    async def __aenter__(self) -> Self:
        self._session = await self._stack.enter_async_context(
            org_session(self._factory, self._organization_id)
        )
        self.case_events = SqlCaseEventRepository(self._session)
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        # Commits on a clean exit and rolls back on an exception, which then propagates.
        await self._stack.__aexit__(exc_type, exc, tb)

    async def publish(self, event: IntegrationEvent) -> None:
        await write_outbox(self._session, event)

    async def lock_organisation(self) -> None:
        await self._session.execute(
            text("SELECT pg_advisory_xact_lock(hashtextextended(:org, 0))"),
            {"org": str(self._organization_id)},
        )
