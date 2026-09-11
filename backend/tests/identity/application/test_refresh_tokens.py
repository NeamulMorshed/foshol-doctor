from datetime import timedelta
from uuid import uuid4

import pytest

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand
from fasol_api.identity.application.refresh_tokens import RefreshRejected, RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

ORG = OrganizationId(uuid4())
P256_KEY = b"P256:device-key"


@pytest.fixture
async def enrolled(codes, make_enrol) -> TokenPair:
    codes.add("ABCDEFGH23", ORG)
    return await make_enrol()(
        EnrolCommand(DeviceId(uuid4()), ORG, P256_KEY, "ABCDEFGH23", "local-dev")
    )


@pytest.fixture
def refresh(world, clock, signatures) -> RefreshTokens:
    return RefreshTokens(lookup=world, uow_factory=world, signatures=signatures, clock=clock)


async def test_a_signed_refresh_rotates_both_tokens(world, clock, enrolled, refresh, sign):
    pair = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    assert isinstance(pair, TokenPair)
    assert pair.refresh_token != enrolled.refresh_token
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is not None


async def test_a_bad_signature_is_refused_and_spends_nothing(enrolled, refresh, sign):
    assert await refresh(enrolled.refresh_token, b"forged") == RefreshRejected("bad_signature")
    assert isinstance(
        await refresh(enrolled.refresh_token, sign(enrolled.refresh_token)), TokenPair
    )


async def test_reusing_a_refresh_token_revokes_its_whole_family(
    world, clock, enrolled, refresh, sign
):
    rotated = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    replay = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    assert replay == RefreshRejected("reused")
    assert await AuthenticateDevice(lookup=world, clock=clock)(rotated.access_token) is None
    assert await refresh(rotated.refresh_token, sign(rotated.refresh_token)) == RefreshRejected(
        "revoked"
    )


async def test_an_expired_refresh_token_is_refused(clock, enrolled, refresh, sign):
    clock.advance(timedelta(days=91))
    assert await refresh(enrolled.refresh_token, sign(enrolled.refresh_token)) == RefreshRejected(
        "expired"
    )


async def test_an_unknown_or_access_token_is_refused(enrolled, refresh, sign):
    assert await refresh("nope", sign("nope")) == RefreshRejected("unknown")
    assert await refresh(enrolled.access_token, sign(enrolled.access_token)) == RefreshRejected(
        "unknown"
    )
