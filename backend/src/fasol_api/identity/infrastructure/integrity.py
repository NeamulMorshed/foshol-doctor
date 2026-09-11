from fasol_api.shared.domain.ids import DeviceId

LOCAL_INTEGRITY_TOKEN = "local-dev"  # noqa: S105 -- fixed local-only sentinel, not a secret


class LocalIntegrityVerifier:
    """Wired only when FASOL_ENV=local (main.create_app)."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool:
        return integrity_token == LOCAL_INTEGRITY_TOKEN


class RejectingIntegrityVerifier:
    """Every other environment until Play Integrity is configured (A7, A13): fail closed."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool:
        return False
