from uuid import uuid4

from fasol_api.identity.infrastructure.integrity import (
    LOCAL_INTEGRITY_TOKEN,
    LocalIntegrityVerifier,
    RejectingIntegrityVerifier,
)
from fasol_api.shared.domain.ids import DeviceId


async def test_local_accepts_only_the_fixed_local_token():
    device = DeviceId(uuid4())
    assert await LocalIntegrityVerifier().verify(LOCAL_INTEGRITY_TOKEN, device)
    assert not await LocalIntegrityVerifier().verify("anything-else", device)


async def test_the_rejecting_verifier_fails_closed():
    assert not await RejectingIntegrityVerifier().verify(LOCAL_INTEGRITY_TOKEN, DeviceId(uuid4()))
