from datetime import UTC, datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_serializer

DeviceEventType = Literal[
    "case_opened", "context_answered", "evidence_added", "quality_check_failed",
    "inference_recorded", "evidence_requested", "evidence_skipped", "incidence_recorded",
    "diagnosis_presented", "treatment_issued", "action_taken", "escalation_raised",
    "visit_requested", "voice_note_attached", "dispute_raised", "follow_up_scheduled",
    "outcome_recorded", "case_shared", "case_closed", "consent_granted", "consent_withdrawn",
]  # fmt: skip


class EventEnvelope(BaseModel):
    model_config = ConfigDict(extra="forbid")

    event_id: UUID
    case_id: UUID
    profile_id: UUID
    organization_id: UUID
    device_id: UUID
    device_seq: int = Field(ge=1)
    type: DeviceEventType
    schema_version: Literal[1]
    device_time: AwareDatetime
    content_version: str = Field(pattern=r"^[a-z0-9-]+@[0-9]+\.[0-9]+\.[0-9]+$")
    model_version: str | None = Field(default=None, min_length=1)
    payload: dict[str, Any]
    payload_sha256: str = Field(pattern=r"^[0-9a-f]{64}$")


class PushRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    device_id: UUID
    events: list[EventEnvelope] = Field(min_length=1, max_length=200)


class Accepted(BaseModel):
    event_id: UUID
    server_seq: int
    duplicate: bool


class Rejected(BaseModel):
    event_id: UUID
    reason: Literal["conflict", "seq_conflict", "forbidden", "profile_claimed", "invalid"]
    retryable: bool


class PushResponse(BaseModel):
    accepted: list[Accepted] = Field(default_factory=list)
    rejected: list[Rejected] = Field(default_factory=list)


def _millis(value: datetime) -> str:
    return value.astimezone(UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")


class PulledEvent(EventEnvelope):
    server_seq: int = Field(ge=1)
    received_at: AwareDatetime

    # Contract timestamps: RFC 3339 UTC with milliseconds.
    @field_serializer("device_time", "received_at")
    def _times(self, value: datetime) -> str:
        return _millis(value)


class PullResponse(BaseModel):
    events: list[PulledEvent]
    next_cursor: int = Field(ge=0)
    has_more: bool
    server_time: AwareDatetime

    @field_serializer("server_time")
    def _time(self, value: datetime) -> str:
        return _millis(value)
