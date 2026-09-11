from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.consent.application.ports import LedgerEntry
from fasol_api.consent.domain.status import ConsentKind
from fasol_api.shared.domain.ids import OrganizationId, ProfileId


class SqlConsentLedger:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def add(self, entry: LedgerEntry) -> bool:
        row = (
            await self._session.execute(
                text(
                    "INSERT INTO consent.ledger "
                    "(event_id, organization_id, profile_id, kind, server_seq) "
                    "VALUES (:event_id, :org, :profile_id, :kind, :server_seq) "
                    "ON CONFLICT (event_id) DO NOTHING RETURNING 1"
                ),
                {
                    "event_id": entry.event_id,
                    "org": self._organization_id,
                    "profile_id": entry.profile_id,
                    "kind": entry.kind,
                    "server_seq": entry.server_seq,
                },
            )
        ).scalar_one_or_none()
        return row is not None

    async def kinds_for(self, profile_id: ProfileId) -> list[ConsentKind]:
        rows = await self._session.execute(
            text("SELECT kind FROM consent.ledger WHERE profile_id = :profile ORDER BY server_seq"),
            {"profile": profile_id},
        )
        return list(rows.scalars())
