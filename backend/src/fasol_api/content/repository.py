from collections.abc import Mapping
from dataclasses import dataclass
from enum import Enum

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


class PublishOutcome(Enum):
    """What publishing one release did (phase-1b review round 1, finding 2)."""

    INSERTED = "inserted"
    DUPLICATE = "duplicate"  # same content_version, byte-identical manifest: a no-op
    CONFLICT = "conflict"  # same content_version, a different manifest: refused, nothing stored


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
    ) -> PublishOutcome:
        """Stores the files and the release in one transaction. A byte-identical republish of
        the same content_version is a no-op (DUPLICATE); a different manifest under the same
        content_version is a CONFLICT and nothing — no file, no release row — is stored, so a
        rejected republish never leaves an orphan file (phase-1b review round 1, finding 2). The
        existing-row check and the insert share this transaction, and locking the row (when it
        exists) with FOR UPDATE serialises a concurrent publish of the same content_version."""
        async with org_session(self._factory, organization_id) as session:
            existing = (
                await session.execute(
                    text(
                        "SELECT manifest, signature FROM content.releases "
                        "WHERE organization_id = :org AND content_version = :cv FOR UPDATE"
                    ),
                    {"org": organization_id, "cv": release.content_version},
                )
            ).one_or_none()
            if existing is not None:
                if (existing.manifest, existing.signature) == (
                    release.manifest,
                    release.signature,
                ):
                    return PublishOutcome.DUPLICATE
                return PublishOutcome.CONFLICT
            for sha256, body in files.items():
                await session.execute(
                    text(
                        "INSERT INTO content.files (sha256, size_bytes, body) "
                        "VALUES (:sha, :size, :body) ON CONFLICT (sha256) DO NOTHING"
                    ),
                    {"sha": sha256, "size": len(body), "body": body},
                )
            await session.execute(
                text(
                    "INSERT INTO content.releases (organization_id, content_version, pack_id, "
                    "version, min_app_version, manifest, signature) VALUES (:org, :cv, :pack, "
                    ":version, :min_app, :manifest, :signature)"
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
        return PublishOutcome.INSERTED
