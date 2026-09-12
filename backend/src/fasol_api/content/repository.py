from collections.abc import Mapping
from dataclasses import dataclass

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session


@dataclass(frozen=True)
class Release:
    content_version: str
    pack_id: str
    version: str
    min_app_version: str
    manifest: str  # the exact signed text
    signature: str  # base64 Ed25519 over manifest


class SqlContentRepository:
    """Pack releases per organisation (RLS), and their content-addressed files. The files
    are shared, because a pack holds nothing personal (phase-1b decision P1b-17)."""

    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def releases(self, organization_id: OrganizationId) -> list[Release]:
        async with org_session(self._factory, organization_id) as session:
            rows = (
                await session.execute(
                    text(
                        "SELECT content_version, pack_id, version, min_app_version, "
                        "manifest, signature FROM content.releases"
                    )
                )
            ).all()
        return [Release(*row) for row in rows]

    async def file(self, sha256: str) -> bytes | None:
        async with self._factory() as session:
            return (
                await session.execute(
                    text("SELECT body FROM content.files WHERE sha256 = :sha"), {"sha": sha256}
                )
            ).scalar_one_or_none()

    async def publish(
        self, organization_id: OrganizationId, release: Release, files: Mapping[str, bytes]
    ) -> bool:
        """Stores the files and the release. Publishing the same version again is a no-op."""
        async with org_session(self._factory, organization_id) as session:
            for sha256, body in files.items():
                await session.execute(
                    text(
                        "INSERT INTO content.files (sha256, size_bytes, body) "
                        "VALUES (:sha, :size, :body) ON CONFLICT (sha256) DO NOTHING"
                    ),
                    {"sha": sha256, "size": len(body), "body": body},
                )
            inserted = await session.execute(
                text(
                    "INSERT INTO content.releases (organization_id, content_version, pack_id, "
                    "version, min_app_version, manifest, signature) VALUES (:org, :cv, :pack, "
                    ":version, :min_app, :manifest, :signature) "
                    "ON CONFLICT (organization_id, content_version) DO NOTHING"
                ),
                {
                    "org": organization_id,
                    "cv": release.content_version,
                    "pack": release.pack_id,
                    "version": release.version,
                    "min_app": release.min_app_version,
                    "manifest": release.manifest,
                    "signature": release.signature,
                },
            )
        return inserted.rowcount == 1
