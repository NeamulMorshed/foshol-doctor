from uuid import uuid4

from fasol_api.identity.application.profile_memberships import ProfileMemberships
from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext


def device_in(org: OrganizationId) -> DeviceContext:
    return DeviceContext(device_id=DeviceId(uuid4()), organization_id=org)


async def test_the_first_device_to_push_a_profile_owns_it(world):
    org = OrganizationId(uuid4())
    first, second = device_in(org), device_in(org)
    profile = ProfileId(uuid4())
    memberships = ProfileMemberships(uow_factory=world)

    assert await memberships.claim_or_verify(first, profile) is True
    assert await memberships.claim_or_verify(first, profile) is True
    assert await memberships.claim_or_verify(second, profile) is False
    assert await memberships.profiles_of(first) == [profile]
    assert await memberships.profiles_of(second) == []


async def test_a_profile_owned_in_another_organisation_is_never_claimable(world):
    profile = ProfileId(uuid4())
    memberships = ProfileMemberships(uow_factory=world)
    await memberships.claim_or_verify(device_in(OrganizationId(uuid4())), profile)

    assert await memberships.claim_or_verify(device_in(OrganizationId(uuid4())), profile) is False
