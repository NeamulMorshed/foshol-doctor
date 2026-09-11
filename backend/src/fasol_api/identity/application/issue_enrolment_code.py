from dataclasses import dataclass
from datetime import datetime, timedelta

from fasol_api.identity.application.ports import Clock, IdentityUnitOfWorkFactory
from fasol_api.identity.domain.tokens import new_enrolment_code, sha256_hex, utcnow
from fasol_api.shared.domain.ids import OrganizationId


@dataclass(frozen=True)
class IssuedCode:
    code: str
    expires_at: datetime
    max_uses: int


class IssueEnrolmentCode:
    """A code a field worker shows as a QR at the onboarding visit (plan §6.1)."""

    def __init__(self, *, uow_factory: IdentityUnitOfWorkFactory, clock: Clock = utcnow) -> None:
        self._uow_factory = uow_factory
        self._clock = clock

    async def __call__(
        self,
        organization_id: OrganizationId,
        *,
        valid_for: timedelta = timedelta(days=30),
        max_uses: int = 50,
    ) -> IssuedCode:
        if max_uses < 1:
            raise ValueError("max_uses must be at least 1")
        code = new_enrolment_code()
        expires_at = self._clock() + valid_for
        async with self._uow_factory(organization_id) as uow:
            await uow.enrolment_codes.add(sha256_hex(code), expires_at, max_uses)
        return IssuedCode(code=code, expires_at=expires_at, max_uses=max_uses)
