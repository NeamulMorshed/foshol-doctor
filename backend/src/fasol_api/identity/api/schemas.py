from datetime import UTC, datetime
from uuid import UUID

from pydantic import AwareDatetime, Base64Bytes, BaseModel, ConfigDict, Field, field_serializer


class EnrolRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    device_id: UUID
    organization_id: UUID
    public_key: Base64Bytes
    enrolment_code: str = Field(min_length=4, max_length=32)
    integrity_token: str = Field(min_length=1, max_length=8192)


class RefreshRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    refresh_token: str = Field(min_length=20, max_length=200)
    signature: Base64Bytes


class TokenResponse(BaseModel):
    organization_id: UUID
    access_token: str
    access_expires_at: AwareDatetime
    refresh_token: str
    refresh_expires_at: AwareDatetime

    # Contract timestamps: RFC 3339 UTC with milliseconds.
    @field_serializer("access_expires_at", "refresh_expires_at")
    def _millis(self, value: datetime) -> str:
        return value.astimezone(UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")
