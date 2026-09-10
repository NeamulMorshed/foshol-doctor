from typing import Annotated
from uuid import UUID

from fastapi import Depends, Header, HTTPException, status

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def device_context(
    settings: Annotated[Settings, Depends(get_settings)],
    x_dev_device_id: Annotated[UUID | None, Header()] = None,
    x_dev_org_id: Annotated[UUID | None, Header()] = None,
) -> DeviceContext:
    # Local-only stand-in until device enrolment lands in Phase 1 (plan §4.3, §6.1).
    if settings.env != "local":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "device enrolment required")
    if x_dev_device_id is None or x_dev_org_id is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "missing X-Dev-Device-Id or X-Dev-Org-Id")
    return DeviceContext(
        device_id=DeviceId(x_dev_device_id), organization_id=OrganizationId(x_dev_org_id)
    )
