from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response, status
from fastapi import Path as PathParam
from pydantic import BaseModel

from fasol_api.content.service import ContentService
from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.principal import DeviceContext

router = APIRouter(prefix="/v1", tags=["content"])

SEMVER = r"^[0-9]+\.[0-9]+\.[0-9]+$"
SHA256 = r"^[0-9a-f]{64}$"


class ManifestResponse(BaseModel):
    """contracts/content/v1/manifest-response.schema.json"""

    content_version: str
    manifest: str
    signature: str


def get_content(request: Request) -> ContentService:
    # Wired in main.create_app, the composition root.
    return request.app.state.content


@router.get(
    "/manifest",
    response_model=ManifestResponse,
    responses={204: {"description": "No pack this app version can read"}},
)
async def manifest(
    ctx: Annotated[DeviceContext, Depends(device_context)],
    content: Annotated[ContentService, Depends(get_content)],
    app_version: Annotated[str, Query(pattern=SEMVER)],
) -> ManifestResponse | Response:
    release = await content.latest(ctx, app_version)
    if release is None:
        return Response(status_code=status.HTTP_204_NO_CONTENT)
    return ManifestResponse(
        content_version=release.content_version,
        manifest=release.manifest,
        signature=release.signature,
    )


@router.get("/content/files/{sha256}", response_class=Response)
async def file(
    sha256: Annotated[str, PathParam(pattern=SHA256)],
    _: Annotated[DeviceContext, Depends(device_context)],
    content: Annotated[ContentService, Depends(get_content)],
) -> Response:
    body = await content.file(sha256)
    if body is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "no such file")
    # Content-addressed, so a file never changes.
    return Response(
        body,
        media_type="application/octet-stream",
        headers={"Cache-Control": "public, max-age=31536000, immutable"},
    )
