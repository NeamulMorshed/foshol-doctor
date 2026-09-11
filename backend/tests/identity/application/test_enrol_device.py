from uuid import uuid4

import pytest

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolRejected
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

ORG = OrganizationId(uuid4())
P256_KEY = b"P256:device-key"


@pytest.fixture
def command() -> EnrolCommand:
    return EnrolCommand(
        device_id=DeviceId(uuid4()),
        organization_id=ORG,
        public_key_der=P256_KEY,
        enrolment_code="abcd-efgh-23",
        integrity_token="local-dev",  # noqa: S106 -- not a secret, the local-dev fake integrity value
    )


async def test_a_valid_code_enrols_the_device_and_issues_working_tokens(
    world, codes, clock, command, make_enrol
):
    codes.add("ABCDEFGH23", ORG)

    pair = await make_enrol()(command)

    assert isinstance(pair, TokenPair)
    assert world.devices[command.device_id].public_key_der == P256_KEY
    ctx = await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token)
    assert (ctx.device_id, ctx.organization_id) == (command.device_id, ORG)


@pytest.mark.parametrize(
    ("setup", "reason"),
    [
        ("integrity", "integrity_failed"),
        ("bad_key", "invalid_public_key"),
        ("no_code", "invalid_code"),
        ("other_org", "organization_mismatch"),
    ],
)
async def test_rejections_enrol_nothing(world, codes, command, make_enrol, setup, reason):
    if setup == "bad_key":
        command = EnrolCommand(**{**command.__dict__, "public_key_der": b"RSA:key"})
    if setup != "no_code":
        codes.add("ABCDEFGH23", OrganizationId(uuid4()) if setup == "other_org" else ORG)

    result = await make_enrol(integrity_ok=setup != "integrity")(command)

    assert result == EnrolRejected(reason)
    assert world.devices == {}
    assert world.tokens == {}


async def test_integrity_is_checked_before_a_code_use_is_spent(
    world, codes, clock, command, make_enrol
):
    codes.add("ABCDEFGH23", ORG, uses=1)

    await make_enrol(integrity_ok=False)(command)

    assert isinstance(await make_enrol()(command), TokenPair)


async def test_the_same_device_and_key_may_enrol_again(world, codes, clock, command, make_enrol):
    codes.add("ABCDEFGH23", ORG, uses=2)
    await make_enrol()(command)

    assert isinstance(await make_enrol()(command), TokenPair)


async def test_a_device_id_enrolled_with_another_key_is_refused(
    world, codes, clock, command, make_enrol
):
    codes.add("ABCDEFGH23", ORG, uses=2)
    await make_enrol()(command)
    other_key = EnrolCommand(**{**command.__dict__, "public_key_der": b"P256:other"})

    assert await make_enrol()(other_key) == EnrolRejected("device_taken")
