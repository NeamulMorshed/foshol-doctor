import secrets
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from pydantic import BaseModel, ConfigDict, Field

from fasol_api.media.service import MediaHooks
from fasol_api.shared.infrastructure.settings import Settings, get_settings

# Internal: only tusd calls this, so it stays out of the OpenAPI contract.
router = APIRouter(prefix="/v1/media", tags=["media"], include_in_schema=False)


# The fields of the tusd v2 HTTP hook body that the hooks use.
class _Upload(BaseModel):
    model_config = ConfigDict(extra="ignore")

    ID: str = ""
    Size: int | None = None
    SizeIsDeferred: bool = False
    MetaData: dict[str, str] = Field(default_factory=dict)
    Storage: dict[str, str] | None = None


class _HttpRequest(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Header: dict[str, list[str]] = Field(default_factory=dict)


class _Event(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Upload: _Upload
    HTTPRequest: _HttpRequest = Field(default_factory=_HttpRequest)


class HookRequest(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Type: str
    Event: _Event


def get_media_hooks(request: Request) -> MediaHooks:
    # Wired in main.create_app, the composition root.
    return request.app.state.media_hooks


def _header(headers: dict[str, list[str]], name: str) -> str | None:
    for key, values in headers.items():
        if key.lower() == name.lower() and values:
            return values[0]
    return None


@router.post("/hooks")
async def hooks(
    body: HookRequest,
    token: Annotated[str, Query()],
    settings: Annotated[Settings, Depends(get_settings)],
    media: Annotated[MediaHooks, Depends(get_media_hooks)],
) -> dict[str, Any]:
    if not secrets.compare_digest(token, settings.tusd_hook_token):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "unknown hook caller")
    upload = body.Event.Upload
    if body.Type == "pre-create":
        decision = await media.pre_create(
            authorization=_header(body.Event.HTTPRequest.Header, "Authorization"),
            metadata=upload.MetaData,
            size=None if upload.SizeIsDeferred else upload.Size,
        )
        if decision.reject:
            return {
                "RejectUpload": True,
                "HTTPResponse": {"StatusCode": decision.status, "Body": decision.body},
            }
        return {"ChangeFileInfo": {"ID": decision.upload_id, "MetaData": decision.metadata}}
    if body.Type == "post-finish":
        storage = upload.Storage or {}
        await media.post_finish(
            metadata=upload.MetaData,
            size=upload.Size or 0,
            storage_key=storage.get("Key", upload.ID),
        )
    return {}
