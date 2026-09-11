from dataclasses import dataclass
from datetime import timedelta
from typing import Literal

from fasol_api.identity.application.ports import (
    Clock,
    IdentityUnitOfWorkFactory,
    SignatureVerifier,
    TokenLookup,
)
from fasol_api.identity.domain.device import TokenPair, issue_pair
from fasol_api.identity.domain.tokens import ACCESS_TTL, REFRESH_TTL, sha256_hex, utcnow


@dataclass(frozen=True)
class RefreshRejected:
    reason: Literal["unknown", "revoked", "expired", "bad_signature", "reused"]


class RefreshTokens:
    """Single-use refresh tokens, signed with the device key (decision P1a-3)."""

    def __init__(
        self,
        *,
        lookup: TokenLookup,
        uow_factory: IdentityUnitOfWorkFactory,
        signatures: SignatureVerifier,
        clock: Clock = utcnow,
        access_ttl: timedelta = ACCESS_TTL,
        refresh_ttl: timedelta = REFRESH_TTL,
    ) -> None:
        self._lookup = lookup
        self._uow_factory = uow_factory
        self._signatures = signatures
        self._clock = clock
        self._ttls = (access_ttl, refresh_ttl)

    async def __call__(
        self, refresh_token: str, signature_der: bytes
    ) -> TokenPair | RefreshRejected:
        now = self._clock()
        token_sha256 = sha256_hex(refresh_token)
        resolved = await self._lookup.resolve(token_sha256, "refresh")
        if resolved is None:
            return RefreshRejected("unknown")
        if resolved.revoked or resolved.device_revoked:
            return RefreshRejected("revoked")
        if resolved.expires_at <= now:
            return RefreshRejected("expired")

        async with self._uow_factory(resolved.organization_id) as uow:
            device = await uow.devices.get(resolved.device_id)
            # Signature before reuse: without the key, nobody can revoke a family.
            if device is None or not self._signatures.verify(
                device.public_key_der, refresh_token.encode(), signature_der
            ):
                return RefreshRejected("bad_signature")
            if resolved.used or not await uow.tokens.mark_used(token_sha256):
                await uow.tokens.revoke_family(resolved.family_id)
                return RefreshRejected("reused")
            pair, rows = issue_pair(device, resolved.family_id, now, *self._ttls)
            await uow.tokens.add(rows)
        return pair
