import base64
import binascii
import hashlib
import json
from collections.abc import Mapping
from typing import Protocol

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

from fasol_api.content.repository import Release
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.domain.principal import DeviceContext


class ContentRepository(Protocol):
    async def releases(self, organization_id: OrganizationId) -> list[Release]: ...

    async def file(self, sha256: str) -> bytes | None: ...

    async def publish(
        self, organization_id: OrganizationId, release: Release, files: Mapping[str, bytes]
    ) -> bool: ...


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

    async def publish(
        self,
        organization_id: OrganizationId,
        manifest: bytes,
        signature: str,
        files: Mapping[str, bytes],
    ) -> Release:
        """Verifies the signature and every file before anything is stored."""
        if self._public_key is None:
            raise PublishRejected("FASOL_PACK_SIGNING_PUBLIC_KEY is not set")
        try:
            self._public_key.verify(base64.b64decode(signature, validate=True), manifest)
        except (InvalidSignature, binascii.Error, ValueError) as error:
            raise PublishRejected("the manifest signature does not verify") from error
        parsed = json.loads(manifest)
        by_sha: dict[str, bytes] = {}
        for entry in parsed["files"]:
            body = files.get(entry["path"])
            if body is None or hashlib.sha256(body).hexdigest() != entry["sha256"]:
                raise PublishRejected(f"{entry['path']} is missing or does not match its sha256")
            by_sha[entry["sha256"]] = body
        release = Release(
            content_version=parsed["content_version"],
            pack_id=parsed["pack_id"],
            version=parsed["version"],
            min_app_version=parsed["min_app_version"],
            manifest=manifest.decode(),
            signature=signature,
        )
        await self._repository.publish(organization_id, release, by_sha)
        return release
