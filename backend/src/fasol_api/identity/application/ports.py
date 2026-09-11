from collections.abc import Callable, Sequence
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol, Self
from uuid import UUID

from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import TokenKind
from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId

Clock = Callable[[], datetime]


@dataclass(frozen=True)
class ResolvedToken:
    device_id: DeviceId
    organization_id: OrganizationId
    family_id: UUID
    expires_at: datetime
    used: bool
    revoked: bool
    device_revoked: bool


class EnrolmentRedemption(Protocol):
    """Before authentication, so not organisation-scoped: spends one use of a live code."""

    async def redeem(self, code_sha256: str) -> OrganizationId | None: ...


class TokenLookup(Protocol):
    """Before authentication, so not organisation-scoped."""

    async def resolve(self, token_sha256: str, kind: TokenKind) -> ResolvedToken | None: ...


class DeviceRepository(Protocol):
    async def get(self, device_id: DeviceId) -> Device | None: ...

    async def add(self, device: Device) -> None: ...


class TokenRepository(Protocol):
    async def add(self, tokens: Sequence[IssuedToken]) -> None: ...

    async def mark_used(self, token_sha256: str) -> bool:
        """False when the token was already used: a concurrent refresh got there first."""
        ...

    async def revoke_family(self, family_id: UUID) -> None: ...


class EnrolmentCodeRepository(Protocol):
    async def add(self, code_sha256: str, expires_at: datetime, max_uses: int) -> None: ...


class ProfileRepository(Protocol):
    async def claim(self, profile_id: ProfileId, device_id: DeviceId) -> DeviceId | None:
        """Claim an unowned profile for the device and return its owner.

        None when another organisation owns the profile.
        """
        ...

    async def of_device(self, device_id: DeviceId) -> list[ProfileId]: ...


class IdentityUnitOfWork(Protocol):
    """One transaction for one organisation."""

    devices: DeviceRepository
    tokens: TokenRepository
    enrolment_codes: EnrolmentCodeRepository
    profiles: ProfileRepository

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


IdentityUnitOfWorkFactory = Callable[[OrganizationId], IdentityUnitOfWork]


class IntegrityVerifier(Protocol):
    """Play Integrity (plan §6.1). Fails closed until A7/A13 configure it."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool: ...


class SignatureVerifier(Protocol):
    """ECDSA P-256 / SHA-256 over DER, as Android Keystore signs (decision P1a-2)."""

    def is_p256_public_key(self, der: bytes) -> bool: ...

    def verify(self, public_key_der: bytes, message: bytes, signature_der: bytes) -> bool: ...
