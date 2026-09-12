import base64
import binascii
import hashlib
import json
import re
from collections.abc import Mapping
from pathlib import Path
from typing import Protocol

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

from fasol_api.content.repository import PublishOutcome, Release
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

# The pack-manifest contract is the source of truth for what a version string and a file path
# are allowed to look like — read from it rather than duplicating (and risking drifting from)
# its patterns (phase-1b review round 1, finding 1).
_SCHEMA = json.loads(
    (
        Path(__file__).resolve().parents[4] / "contracts/content/v1/pack-manifest.schema.json"
    ).read_text()
)
_VERSION_PATTERN = re.compile(_SCHEMA["properties"]["version"]["pattern"])
_MIN_APP_VERSION_PATTERN = re.compile(_SCHEMA["properties"]["min_app_version"]["pattern"])
_PATH_PATTERN = re.compile(_SCHEMA["properties"]["files"]["items"]["properties"]["path"]["pattern"])


class ContentRepository(Protocol):
    async def releases(self, organization_id: OrganizationId) -> list[Release]: ...

    async def file(self, sha256: str) -> bytes | None: ...

    async def publish(
        self, organization_id: OrganizationId, release: Release, files: Mapping[str, bytes]
    ) -> PublishOutcome: ...


class PublishRejected(Exception):
    def __init__(self, reason: str) -> None:
        super().__init__(reason)
        self.reason = reason


def load_public_key(b64: str | None) -> Ed25519PublicKey | None:
    if not b64:
        return None
    return Ed25519PublicKey.from_public_bytes(base64.b64decode(b64))


def _version(value: str) -> tuple[int, ...]:
    return tuple(int(part) for part in value.split("."))


class ContentService:
    """Pack releases for devices (plan §4.3 GET /v1/manifest, §4.4)."""

    def __init__(
        self, *, repository: ContentRepository, public_key: Ed25519PublicKey | None
    ) -> None:
        self._repository = repository
        self._public_key = public_key

    async def latest(self, device: DeviceContext, app_version: str) -> Release | None:
        compatible = [
            r
            for r in await self._repository.releases(device.organization_id)
            if _version(r.min_app_version) <= _version(app_version)
        ]
        return max(compatible, key=lambda r: _version(r.version), default=None)

    async def file(self, sha256: str) -> bytes | None:
        return await self._repository.file(sha256)

    def verify(self, manifest: bytes, signature: str) -> dict:
        """Verifies the Ed25519 signature over the manifest's exact bytes, then parses and
        validates its shape. Nothing about a listed file — including its path — is trusted
        before this returns (phase-1b review round 1, finding 1). A bad version string is
        refused here too, so a published release can never make GET /v1/manifest's version
        comparison blow up for the whole organisation later (review Minor 1)."""
        if self._public_key is None:
            raise PublishRejected("FASOL_PACK_SIGNING_PUBLIC_KEY is not set")
        try:
            self._public_key.verify(base64.b64decode(signature, validate=True), manifest)
        except (InvalidSignature, binascii.Error, ValueError) as error:
            raise PublishRejected("the manifest signature does not verify") from error
        try:
            parsed = json.loads(manifest)
        except json.JSONDecodeError as error:
            raise PublishRejected("the manifest is not valid JSON") from error
        if not isinstance(parsed, dict) or parsed.get("format") != 1:
            raise PublishRejected("manifest format is not 1")
        version = parsed.get("version")
        if not isinstance(version, str) or not _VERSION_PATTERN.match(version):
            raise PublishRejected("version does not match the pack-manifest schema")
        min_app_version = parsed.get("min_app_version")
        if not isinstance(min_app_version, str) or not _MIN_APP_VERSION_PATTERN.match(
            min_app_version
        ):
            raise PublishRejected("min_app_version does not match the pack-manifest schema")
        files = parsed.get("files")
        if not isinstance(files, list) or not files:
            raise PublishRejected("files is missing or empty")
        for entry in files:
            path = entry.get("path") if isinstance(entry, dict) else None
            if not isinstance(path, str) or not _PATH_PATTERN.match(path):
                raise PublishRejected(f"{path!r} is not an allowed file path")
        return parsed

    async def publish(
        self,
        organization_id: OrganizationId,
        manifest: bytes,
        signature: str,
        files: Mapping[str, bytes],
    ) -> tuple[Release, bool]:
        """Verifies the signature and every file before anything is stored. Returns the release
        and whether this call is the one that stored it — False for an idempotent republish of
        the same content_version with a byte-identical manifest."""
        parsed = self.verify(manifest, signature)
        by_sha: dict[str, bytes] = {}
        for entry in parsed["files"]:
            path = entry["path"]
            body = files.get(path)
            size = entry.get("size")
            sha256 = entry.get("sha256")
            if (
                body is None
                or not isinstance(size, int)
                or len(body) != size
                or not isinstance(sha256, str)
                or hashlib.sha256(body).hexdigest() != sha256
            ):
                raise PublishRejected(f"{path} is missing or does not match its size/sha256")
            by_sha[sha256] = body
        release = Release(
            content_version=parsed["content_version"],
            pack_id=parsed["pack_id"],
            version=parsed["version"],
            min_app_version=parsed["min_app_version"],
            manifest=manifest.decode(),
            signature=signature,
        )
        outcome = await self._repository.publish(organization_id, release, by_sha)
        if outcome is PublishOutcome.CONFLICT:
            raise PublishRejected(
                f"content_version {release.content_version} is already published "
                "with a different manifest"
            )
        return release, outcome is PublishOutcome.INSERTED
