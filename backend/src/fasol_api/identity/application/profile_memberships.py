from fasol_api.identity.application.ports import IdentityUnitOfWorkFactory
from fasol_api.shared.domain.ids import ProfileId
from fasol_api.shared.domain.principal import DeviceContext


class ProfileMemberships:
    """identity's public API for device_profiles membership (plan §4.3).

    Other modules reach it only through their own ports, wired in main.
    """

    def __init__(self, *, uow_factory: IdentityUnitOfWorkFactory) -> None:
        self._uow_factory = uow_factory

    async def claim_or_verify(self, principal: DeviceContext, profile_id: ProfileId) -> bool:
        async with self._uow_factory(principal.organization_id) as uow:
            owner = await uow.profiles.claim(profile_id, principal.device_id)
        return owner == principal.device_id

    async def profiles_of(self, principal: DeviceContext) -> list[ProfileId]:
        async with self._uow_factory(principal.organization_id) as uow:
            return await uow.profiles.of_device(principal.device_id)
