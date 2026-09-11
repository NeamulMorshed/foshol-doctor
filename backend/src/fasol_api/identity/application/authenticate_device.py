from fasol_api.identity.application.ports import Clock, TokenLookup
from fasol_api.identity.domain.tokens import sha256_hex, utcnow
from fasol_api.shared.domain.principal import DeviceContext


class AuthenticateDevice:
    def __init__(self, *, lookup: TokenLookup, clock: Clock = utcnow) -> None:
        self._lookup = lookup
        self._clock = clock

    async def __call__(self, access_token: str) -> DeviceContext | None:
        resolved = await self._lookup.resolve(sha256_hex(access_token), "access")
        if (
            resolved is None
            or resolved.revoked
            or resolved.device_revoked
            or resolved.expires_at <= self._clock()
        ):
            return None
        return DeviceContext(device_id=resolved.device_id, organization_id=resolved.organization_id)
