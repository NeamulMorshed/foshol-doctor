from collections.abc import Awaitable, Callable, Mapping
from dataclasses import dataclass, field
from typing import Protocol
from uuid import UUID

from fasol_api.media.repository import MediaObject
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

# A ~1024 px JPEG or a 60 s voice note is well under this (plan §3.2).
MAX_UPLOAD_BYTES = 5 * 1024 * 1024

Authenticate = Callable[[str], Awaitable[DeviceContext | None]]


class MediaRepository(Protocol):
    async def record(self, obj: MediaObject) -> None: ...


@dataclass(frozen=True)
class HookDecision:
    reject: bool
    status: int = 200
    body: str = ""
    upload_id: str | None = None
    metadata: dict[str, str] = field(default_factory=dict)


def _rejected(status: int, body: str) -> HookDecision:
    return HookDecision(reject=True, status=status, body=body)


class MediaHooks:
    """tusd's pre-create and post-finish hooks (plan §4.3, §6.5)."""

    def __init__(self, *, authenticate: Authenticate, repository: MediaRepository) -> None:
        self._authenticate = authenticate
        self._repository = repository

    async def pre_create(
        self, *, authorization: str | None, metadata: Mapping[str, str], size: int | None
    ) -> HookDecision:
        scheme, _, token = (authorization or "").partition(" ")
        device = await self._authenticate(token) if scheme.lower() == "bearer" and token else None
        if device is None:
            return _rejected(401, "invalid or expired access token")
        try:
            evidence_id = UUID(metadata.get("evidence_id", ""))
        except ValueError:
            return _rejected(400, "evidence_id must be a UUID")
        if size is None or size > MAX_UPLOAD_BYTES:
            return _rejected(413, f"uploads must declare a length of at most {MAX_UPLOAD_BYTES}")
        # The server's view replaces whatever the client sent (decision P1a-6).
        return HookDecision(
            reject=False,
            upload_id=str(evidence_id),
            metadata={
                "evidence_id": str(evidence_id),
                "organization_id": str(device.organization_id),
                "device_id": str(device.device_id),
            },
        )

    async def post_finish(
        self, *, metadata: Mapping[str, str], size: int, storage_key: str
    ) -> None:
        await self._repository.record(
            MediaObject(
                evidence_id=UUID(metadata["evidence_id"]),
                organization_id=OrganizationId(UUID(metadata["organization_id"])),
                device_id=DeviceId(UUID(metadata["device_id"])),
                size_bytes=size,
                storage_key=storage_key,
            )
        )
