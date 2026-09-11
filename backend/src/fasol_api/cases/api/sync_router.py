from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status

from fasol_api.cases.api.schemas import (
    Accepted,
    EventEnvelope,
    PulledEvent,
    PullResponse,
    PushRequest,
    PushResponse,
    Rejected,
)
from fasol_api.cases.application.ingest_events import IngestEvents, IngestResult
from fasol_api.cases.application.ports import PulledRecord
from fasol_api.cases.application.pull_events import PullEvents
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext

router = APIRouter(prefix="/v1/sync", tags=["sync"])


def get_ingest_events(request: Request) -> IngestEvents:
    # Wired in main.create_app, the composition root.
    return request.app.state.ingest_events


def get_pull_events(request: Request) -> PullEvents:
    return request.app.state.pull_events


@router.post("/push", response_model=PushResponse)
async def push(
    body: PushRequest,
    ctx: Annotated[DeviceContext, Depends(device_context)],
    ingest: Annotated[IngestEvents, Depends(get_ingest_events)],
) -> PushResponse:
    if body.device_id != ctx.device_id:
        raise HTTPException(
            status.HTTP_403_FORBIDDEN, "device_id does not match the authenticated device"
        )
    return _response(await ingest(ctx, [_record(event) for event in body.events]))


def _record(envelope: EventEnvelope) -> CaseEventRecord:
    return CaseEventRecord(
        event_id=EventId(envelope.event_id),
        case_id=CaseId(envelope.case_id),
        profile_id=ProfileId(envelope.profile_id),
        organization_id=OrganizationId(envelope.organization_id),
        device_id=DeviceId(envelope.device_id),
        device_seq=envelope.device_seq,
        type=envelope.type,
        schema_version=envelope.schema_version,
        device_time=envelope.device_time,
        content_version=envelope.content_version,
        model_version=envelope.model_version,
        payload=envelope.payload,
        payload_sha256=envelope.payload_sha256,
    )


def _response(result: IngestResult) -> PushResponse:
    return PushResponse(
        accepted=[
            Accepted(event_id=a.event_id, server_seq=a.server_seq, duplicate=a.duplicate)
            for a in result.accepted
        ],
        rejected=[
            Rejected(event_id=r.event_id, reason=r.reason, retryable=r.retryable)
            for r in result.rejected
        ],
    )


@router.get("/pull", response_model=PullResponse)
async def pull(
    ctx: Annotated[DeviceContext, Depends(device_context)],
    use_case: Annotated[PullEvents, Depends(get_pull_events)],
    cursor: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=500)] = 200,
) -> PullResponse:
    page = await use_case(ctx, cursor=cursor, limit=limit)
    return PullResponse(
        events=[_pulled(stored) for stored in page.events],
        next_cursor=page.next_cursor,
        has_more=page.has_more,
        server_time=page.server_time,
    )


def _pulled(stored: PulledRecord) -> PulledEvent:
    record = stored.record
    return PulledEvent(
        event_id=record.event_id,
        case_id=record.case_id,
        profile_id=record.profile_id,
        organization_id=record.organization_id,
        device_id=record.device_id,
        device_seq=record.device_seq,
        type=record.type,
        schema_version=record.schema_version,
        device_time=record.device_time,
        content_version=record.content_version,
        model_version=record.model_version,
        payload=dict(record.payload),
        payload_sha256=record.payload_sha256,
        server_seq=stored.server_seq,
        received_at=stored.received_at,
    )
