from dataclasses import dataclass
from datetime import timedelta
from typing import Literal
from uuid import uuid4

from fasol_api.identity.application.ports import (
    Clock,
    EnrolmentRedemption,
    IdentityUnitOfWorkFactory,
    IntegrityVerifier,
    SignatureVerifier,
)
from fasol_api.identity.domain.device import Device, TokenPair, issue_pair
from fasol_api.identity.domain.tokens import (
    ACCESS_TTL,
    REFRESH_TTL,
    normalise_code,
    sha256_hex,
    utcnow,
)
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

EnrolRejection = Literal[
    "integrity_failed",
    "invalid_public_key",
    "invalid_code",
    "organization_mismatch",
    "device_taken",
]


@dataclass(frozen=True)
class EnrolCommand:
    device_id: DeviceId
    organization_id: OrganizationId  # the app's build-time organisation (decision P1a-1)
    public_key_der: bytes
    enrolment_code: str
    integrity_token: str


@dataclass(frozen=True)
class EnrolRejected:
    reason: EnrolRejection


class EnrolDevice:
    def __init__(
        self,
        *,
        codes: EnrolmentRedemption,
        uow_factory: IdentityUnitOfWorkFactory,
        integrity: IntegrityVerifier,
        signatures: SignatureVerifier,
        clock: Clock = utcnow,
        access_ttl: timedelta = ACCESS_TTL,
        refresh_ttl: timedelta = REFRESH_TTL,
    ) -> None:
        self._codes = codes
        self._uow_factory = uow_factory
        self._integrity = integrity
        self._signatures = signatures
        self._clock = clock
        self._ttls = (access_ttl, refresh_ttl)

    async def __call__(self, command: EnrolCommand) -> TokenPair | EnrolRejected:
        # Cheap checks first, so a bad request never spends a use of the code.
        if not await self._integrity.verify(command.integrity_token, command.device_id):
            return EnrolRejected("integrity_failed")
        if not self._signatures.is_p256_public_key(command.public_key_der):
            return EnrolRejected("invalid_public_key")
        organization_id = await self._codes.redeem(
            sha256_hex(normalise_code(command.enrolment_code))
        )
        if organization_id is None:
            return EnrolRejected("invalid_code")
        if organization_id != command.organization_id:
            return EnrolRejected("organization_mismatch")

        async with self._uow_factory(organization_id) as uow:
            device = await uow.devices.get(command.device_id)
            if device is not None and (
                device.revoked or device.public_key_der != command.public_key_der
            ):
                return EnrolRejected("device_taken")
            if device is None:
                device = Device(command.device_id, organization_id, command.public_key_der)
                await uow.devices.add(device)
            pair, rows = issue_pair(device, uuid4(), self._clock(), *self._ttls)
            await uow.tokens.add(rows)
        return pair
