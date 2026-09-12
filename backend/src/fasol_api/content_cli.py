import argparse
import asyncio
import sys
from pathlib import Path
from uuid import UUID

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.content.repository import Release, SqlContentRepository
from fasol_api.content.service import ContentService, PublishRejected, load_public_key
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import get_settings


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        prog="fasol-publish-pack",
        description="Publish a built, signed content pack (plan §4.4; phase-1b Task 13).",
    )
    parser.add_argument("built_dir", type=Path)
    parser.add_argument("--organization-id", type=UUID, required=True)
    args = parser.parse_args(argv)
    try:
        release, is_new = asyncio.run(
            _publish(OrganizationId(args.organization_id), args.built_dir)
        )
    except PublishRejected as error:
        print(f"rejected: {error.reason}", file=sys.stderr)
        raise SystemExit(1) from None
    print(release.content_version if is_new else f"{release.content_version}: already published")


async def _publish(organization_id: OrganizationId, built: Path) -> tuple[Release, bool]:
    settings = get_settings()
    # The owner role publishes; the API's role can only read content (migration 0008).
    engine = create_async_engine(settings.migration_database_url)
    try:
        service = ContentService(
            repository=SqlContentRepository(async_sessionmaker(engine, expire_on_commit=False)),
            public_key=load_public_key(settings.pack_signing_public_key),
        )
        manifest, signature = await asyncio.to_thread(_read_manifest, built)
        # Verify the signature and validate the manifest's shape before trusting anything it
        # lists — including a file's path — with a disk read (phase-1b review round 1, finding
        # 1). A listed path is only ever read from inside `built`, never followed elsewhere.
        parsed = service.verify(manifest, signature)
        files = await asyncio.to_thread(_read_listed_files, built, parsed["files"])
        return await service.publish(organization_id, manifest, signature, files)
    finally:
        await engine.dispose()


def _read_manifest(built: Path) -> tuple[bytes, str]:
    manifest = (built / "manifest.json").read_bytes()
    signature = (built / "manifest.sig").read_text().strip()
    return manifest, signature


def _read_listed_files(built: Path, entries: list[dict]) -> dict[str, bytes]:
    """Reads only paths that already passed ContentService.verify's shape check, and only from
    inside `built` — an entry can never make this read a file outside it (finding 1)."""
    resolved_built = built.resolve()
    files: dict[str, bytes] = {}
    for entry in entries:
        path = entry["path"]
        resolved = (built / path).resolve()
        if not resolved.is_relative_to(resolved_built):
            raise PublishRejected(f"{path} escapes the pack directory")
        try:
            files[path] = resolved.read_bytes()
        except FileNotFoundError as error:
            raise PublishRejected(f"{path} is missing") from error
    return files
