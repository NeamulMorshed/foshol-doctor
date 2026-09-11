from dataclasses import dataclass
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.infrastructure.db import org_session


@dataclass(frozen=True)
class MediaObject:
    evidence_id: UUID
    organization_id: OrganizationId
    device_id: DeviceId
    size_bytes: int
    storage_key: str


class SqlMediaRepository:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def record(self, obj: MediaObject) -> None:
        # tusd may retry a hook, so recording twice is a no-op.
        async with org_session(self._factory, obj.organization_id) as session:
            await session.execute(
                text(
                    "INSERT INTO media.objects "
                    "(evidence_id, organization_id, device_id, size_bytes, storage_key) "
                    "VALUES "
                    "(:evidence_id, :organization_id, :device_id, :size_bytes, :storage_key) "
                    "ON CONFLICT (evidence_id) DO NOTHING"
                ),
                {
                    "evidence_id": obj.evidence_id,
                    "organization_id": obj.organization_id,
                    "device_id": obj.device_id,
                    "size_bytes": obj.size_bytes,
                    "storage_key": obj.storage_key,
                },
            )

    async def get(self, organization_id: OrganizationId, evidence_id: UUID) -> MediaObject | None:
        async with org_session(self._factory, organization_id) as session:
            row = (
                await session.execute(
                    text(
                        "SELECT evidence_id, organization_id, device_id, size_bytes, storage_key "
                        "FROM media.objects WHERE evidence_id = :id"
                    ),
                    {"id": evidence_id},
                )
            ).one_or_none()
        if row is None:
            return None
        return MediaObject(
            row.evidence_id, OrganizationId(row.organization_id), DeviceId(row.device_id),
            row.size_bytes, row.storage_key,
        )  # fmt: skip
