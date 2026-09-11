from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId

pytestmark = pytest.mark.integration

LATER = datetime.now(UTC) + timedelta(days=1)


async def add_code(factory, org, code, *, expires_at=LATER, max_uses=1):
    async with SqlIdentityUnitOfWork(factory, org) as uow:
        await uow.enrolment_codes.add(sha256_hex(code), expires_at, max_uses)


async def add_device(factory, org) -> Device:
    device = Device(DeviceId(uuid4()), org, b"der-public-key")
    async with SqlIdentityUnitOfWork(factory, org) as uow:
        await uow.devices.add(device)
    return device


def token(device, kind="access", family=None, expires_at=LATER) -> IssuedToken:
    return IssuedToken(
        sha256_hex(uuid4().hex), kind, device.device_id, device.organization_id,
        family or uuid4(), expires_at,
    )  # fmt: skip


async def test_a_code_redeems_to_its_organisation_until_its_uses_run_out(session_factory):
    org = OrganizationId(uuid4())
    code = uuid4().hex
    await add_code(session_factory, org, code, max_uses=2)
    redeem = SqlEnrolmentRedemption(session_factory).redeem

    assert [await redeem(sha256_hex(code)) for _ in range(3)] == [org, org, None]


async def test_expired_and_unknown_codes_redeem_to_nothing(session_factory):
    org = OrganizationId(uuid4())
    code = uuid4().hex
    await add_code(session_factory, org, code, expires_at=datetime.now(UTC) - timedelta(seconds=1))
    redeem = SqlEnrolmentRedemption(session_factory).redeem

    assert await redeem(sha256_hex(code)) is None
    assert await redeem(sha256_hex("NO-SUCH-CODE")) is None


async def test_a_device_is_visible_only_inside_its_organisation(session_factory):
    org = OrganizationId(uuid4())
    device = await add_device(session_factory, org)

    async with SqlIdentityUnitOfWork(session_factory, org) as uow:
        assert await uow.devices.get(device.device_id) == device
    async with SqlIdentityUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.devices.get(device.device_id) is None


async def test_tokens_resolve_by_hash_and_kind_before_authentication(session_factory):
    device = await add_device(session_factory, OrganizationId(uuid4()))
    access = token(device)
    async with SqlIdentityUnitOfWork(session_factory, device.organization_id) as uow:
        await uow.tokens.add([access])
    lookup = SqlTokenLookup(session_factory)

    resolved = await lookup.resolve(access.token_sha256, "access")

    assert (resolved.device_id, resolved.organization_id, resolved.family_id) == (
        device.device_id, device.organization_id, access.family_id,
    )  # fmt: skip
    assert (resolved.used, resolved.revoked, resolved.device_revoked) == (False, False, False)
    assert await lookup.resolve(access.token_sha256, "refresh") is None


async def test_a_token_is_marked_used_once_and_a_family_revokes_together(session_factory):
    device = await add_device(session_factory, OrganizationId(uuid4()))
    family = uuid4()
    refresh, access = token(device, "refresh", family), token(device, "access", family)
    async with SqlIdentityUnitOfWork(session_factory, device.organization_id) as uow:
        await uow.tokens.add([refresh, access])
        assert await uow.tokens.mark_used(refresh.token_sha256) is True
        assert await uow.tokens.mark_used(refresh.token_sha256) is False
        await uow.tokens.revoke_family(family)
    lookup = SqlTokenLookup(session_factory)

    assert (await lookup.resolve(access.token_sha256, "access")).revoked is True
    assert (await lookup.resolve(refresh.token_sha256, "refresh")).used is True


async def test_the_app_role_sees_no_identity_rows_without_an_organisation(session_factory):
    await add_device(session_factory, OrganizationId(uuid4()))
    async with session_factory() as session:
        count = (await session.execute(text("SELECT count(*) FROM identity.devices"))).scalar_one()
    assert count == 0


async def test_a_profile_is_claimed_once_and_listed_for_its_owner(session_factory):
    org = OrganizationId(uuid4())
    first, second = DeviceId(uuid4()), DeviceId(uuid4())
    profile = ProfileId(uuid4())

    async with SqlIdentityUnitOfWork(session_factory, org) as uow:
        assert await uow.profiles.claim(profile, first) == first
        assert await uow.profiles.claim(profile, second) == first
        assert await uow.profiles.of_device(first) == [profile]
    async with SqlIdentityUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.profiles.claim(profile, second) is None
