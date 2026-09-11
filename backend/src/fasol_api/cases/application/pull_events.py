from collections.abc import Callable
from dataclasses import dataclass
from datetime import UTC, datetime

from fasol_api.cases.application.ports import ProfileAccess, PulledRecord, UnitOfWorkFactory
from fasol_api.shared.domain.principal import DeviceContext


@dataclass(frozen=True)
class PullPage:
    events: list[PulledRecord]
    next_cursor: int
    has_more: bool
    server_time: datetime


def _utcnow() -> datetime:
    return datetime.now(UTC)


class PullEvents:
    """The device's profiles' events written elsewhere, after its cursor (plan §4.3)."""

    def __init__(
        self,
        *,
        uow_factory: UnitOfWorkFactory,
        profiles: ProfileAccess,
        clock: Callable[[], datetime] = _utcnow,
    ) -> None:
        self._uow_factory = uow_factory
        self._profiles = profiles
        self._clock = clock

    async def __call__(self, principal: DeviceContext, *, cursor: int, limit: int) -> PullPage:
        profile_ids = list(await self._profiles.profiles_of(principal))
        rows: list[PulledRecord] = []
        if profile_ids:
            async with self._uow_factory(principal.organization_id) as uow:
                rows = await uow.case_events.page(
                    after=cursor,
                    profile_ids=profile_ids,
                    exclude_device=principal.device_id,
                    limit=limit + 1,
                )
        events = rows[:limit]
        return PullPage(
            events=events,
            next_cursor=events[-1].server_seq if events else cursor,
            has_more=len(rows) > limit,
            server_time=self._clock(),
        )
