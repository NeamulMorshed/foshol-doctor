from typing import Annotated
from uuid import UUID

from fastapi import Depends, Header, HTTPException, Request, status

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def _unauthorised(detail: str) -> HTTPException:
    return HTTPException(
        status.HTTP_401_UNAUTHORIZED, detail, headers={"WWW-Authenticate": "Bearer"}
    )


async def device_context(
    request: Request,
    settings: Annotated[Settings, Depends(get_settings)],
    authorization: Annotated[str | None, Header()] = None,
    x_dev_device_id: Annotated[UUID | None, Header()] = None,
    x_dev_org_id: Annotated[UUID | None, Header()] = None,
) -> DeviceContext:
    if authorization is not None:
        scheme, _, token = authorization.partition(" ")
        ctx = None
        if scheme.lower() == "bearer" and token:
            ctx = await request.app.state.authenticate_device(token)
        if ctx is None:
            raise _unauthorised("invalid or expired access token")
        return ctx
    # Local-only stand-in, kept so local tools and the Phase 0 exit test run without enrolment.
    if settings.env == "local" and x_dev_device_id is not None and x_dev_org_id is not None:
        return DeviceContext(
            device_id=DeviceId(x_dev_device_id), organization_id=OrganizationId(x_dev_org_id)
        )
    raise _unauthorised("device enrolment required")
