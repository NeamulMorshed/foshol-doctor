from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Request, status

from fasol_api.identity.api.schemas import EnrolRequest, RefreshRequest, TokenResponse
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolDevice, EnrolRejected
from fasol_api.identity.application.refresh_tokens import RefreshRejected, RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

router = APIRouter(prefix="/v1", tags=["identity"])


# Wired in main.create_app, the composition root.
def get_enrol_device(request: Request) -> EnrolDevice:
    return request.app.state.enrol_device


def get_refresh_tokens(request: Request) -> RefreshTokens:
    return request.app.state.refresh_tokens


@router.post("/devices/enrol", response_model=TokenResponse)
async def enrol(
    body: EnrolRequest, use_case: Annotated[EnrolDevice, Depends(get_enrol_device)]
) -> TokenResponse:
    result = await use_case(
        EnrolCommand(
            device_id=DeviceId(body.device_id),
            organization_id=OrganizationId(body.organization_id),
            public_key_der=body.public_key,
            enrolment_code=body.enrolment_code,
            integrity_token=body.integrity_token,
        )
    )
    if isinstance(result, EnrolRejected):
        raise HTTPException(status.HTTP_403_FORBIDDEN, result.reason)
    return _tokens(result)


@router.post("/auth/refresh", response_model=TokenResponse)
async def refresh(
    body: RefreshRequest, use_case: Annotated[RefreshTokens, Depends(get_refresh_tokens)]
) -> TokenResponse:
    result = await use_case(body.refresh_token, body.signature)
    if isinstance(result, RefreshRejected):
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, result.reason, headers={"WWW-Authenticate": "Bearer"}
        )
    return _tokens(result)


def _tokens(pair: TokenPair) -> TokenResponse:
    return TokenResponse(
        organization_id=pair.organization_id,
        access_token=pair.access_token,
        access_expires_at=pair.access_expires_at,
        refresh_token=pair.refresh_token,
        refresh_expires_at=pair.refresh_expires_at,
    )
