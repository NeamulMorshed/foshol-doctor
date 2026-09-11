from dataclasses import dataclass
from datetime import datetime, timedelta
from uuid import UUID

from fasol_api.identity.domain.tokens import TokenKind, new_token, sha256_hex
from fasol_api.shared.domain.ids import DeviceId, OrganizationId


@dataclass(frozen=True)
class Device:
    device_id: DeviceId
    organization_id: OrganizationId
    public_key_der: bytes
    revoked: bool = False


@dataclass(frozen=True)
class IssuedToken:
    """What the server keeps: a hash, never the token itself."""

    token_sha256: str
    kind: TokenKind
    device_id: DeviceId
    organization_id: OrganizationId
    family_id: UUID
    expires_at: datetime


@dataclass(frozen=True)
class TokenPair:
    """What the device gets, once."""

    organization_id: OrganizationId
    access_token: str
    access_expires_at: datetime
    refresh_token: str
    refresh_expires_at: datetime


def issue_pair(
    device: Device,
    family_id: UUID,
    now: datetime,
    access_ttl: timedelta,
    refresh_ttl: timedelta,
) -> tuple[TokenPair, list[IssuedToken]]:
    access, refresh = new_token(), new_token()
    pair = TokenPair(
        organization_id=device.organization_id,
        access_token=access,
        access_expires_at=now + access_ttl,
        refresh_token=refresh,
        refresh_expires_at=now + refresh_ttl,
    )
    rows = [
        IssuedToken(
            sha256_hex(secret), kind, device.device_id, device.organization_id, family_id, expiry
        )
        for secret, kind, expiry in (
            (access, "access", pair.access_expires_at),
            (refresh, "refresh", pair.refresh_expires_at),
        )
    ]
    return pair, rows
