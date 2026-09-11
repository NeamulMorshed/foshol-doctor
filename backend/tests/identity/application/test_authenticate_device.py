from dataclasses import replace
from datetime import timedelta
from uuid import uuid4

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

P256_KEY = b"P256:device-key"


async def enrolled(codes, make_enrol):
    org = OrganizationId(uuid4())
    codes.add("ABCDEFGH23", org)
    command = EnrolCommand(DeviceId(uuid4()), org, P256_KEY, "ABCDEFGH23", "local-dev")
    return command.device_id, await make_enrol()(command)


async def test_a_live_access_token_authenticates(world, codes, clock, make_enrol):
    device_id, pair = await enrolled(codes, make_enrol)
    ctx = await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token)
    assert ctx.device_id == device_id


async def test_an_access_token_expires_after_an_hour(world, codes, clock, make_enrol):
    _, pair = await enrolled(codes, make_enrol)
    clock.advance(timedelta(hours=1))
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is None


async def test_a_refresh_token_is_not_an_access_token(world, codes, clock, make_enrol):
    _, pair = await enrolled(codes, make_enrol)
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.refresh_token) is None


async def test_a_revoked_device_is_refused(world, codes, clock, make_enrol):
    device_id, pair = await enrolled(codes, make_enrol)
    world.devices[device_id] = replace(world.devices[device_id], revoked=True)
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is None
