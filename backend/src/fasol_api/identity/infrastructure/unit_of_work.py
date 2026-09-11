from contextlib import AsyncExitStack
from typing import Self

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.identity.infrastructure.sql_identity import (
    SqlDeviceRepository,
    SqlEnrolmentCodeRepository,
    SqlProfileRepository,
    SqlTokenRepository,
)
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session


class SqlIdentityUnitOfWork:
    """One organisation-scoped transaction over the identity tables."""

    def __init__(
        self, factory: async_sessionmaker[AsyncSession], organization_id: OrganizationId
    ) -> None:
        self._factory = factory
        self._organization_id = organization_id
        self._stack = AsyncExitStack()

    async def __aenter__(self) -> Self:
        session = await self._stack.enter_async_context(
            org_session(self._factory, self._organization_id)
        )
        self.devices = SqlDeviceRepository(session)
        self.tokens = SqlTokenRepository(session)
        self.enrolment_codes = SqlEnrolmentCodeRepository(session, self._organization_id)
        self.profiles = SqlProfileRepository(session, self._organization_id)
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        # Commits on a clean exit and rolls back on an exception, which then propagates.
        await self._stack.__aexit__(exc_type, exc, tb)
