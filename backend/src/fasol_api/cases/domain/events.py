from collections.abc import Mapping
from dataclasses import dataclass
from datetime import datetime
from typing import Any

from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext


@dataclass(frozen=True)
class CaseEventRecord:
    """A device-authored case event as received, before the server assigns server_seq."""

    event_id: EventId
    case_id: CaseId
    profile_id: ProfileId
    organization_id: OrganizationId
    device_id: DeviceId
    device_seq: int
    type: str
    schema_version: int
    device_time: datetime
    content_version: str
    model_version: str | None
    payload: Mapping[str, Any]
    payload_sha256: str

    def pushed_by(self, principal: DeviceContext) -> bool:
        return (
            self.organization_id == principal.organization_id
            and self.device_id == principal.device_id
        )

    def is_well_formed(self) -> bool:
        # Consent events form one stream per profile (contracts/README.md).
        return not self.type.startswith("consent_") or self.case_id == self.profile_id
