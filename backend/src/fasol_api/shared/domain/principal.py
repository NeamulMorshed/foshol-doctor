from dataclasses import dataclass

from fasol_api.shared.domain.ids import DeviceId, OrganizationId


# The authenticated device a request acts for. identity's api layer produces it and use
# cases receive it explicitly (amendment-01 rev 2 §4.1, tenancy).
@dataclass(frozen=True)
class DeviceContext:
    device_id: DeviceId
    organization_id: OrganizationId
