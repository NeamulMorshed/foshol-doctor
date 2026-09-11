import json
from collections.abc import Sequence
from dataclasses import asdict

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.cases.application.ports import PulledRecord, StoredEvent
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId

_INSERT = text(
    """
    INSERT INTO cases.case_events (
        event_id, organization_id, device_id, device_seq, case_id, profile_id, type,
        schema_version, device_time, content_version, model_version, payload, payload_sha256
    ) VALUES (
        :event_id, :organization_id, :device_id, :device_seq, :case_id, :profile_id, :type,
        :schema_version, :device_time, :content_version, :model_version,
        CAST(:payload AS jsonb), :payload_sha256
    )
    ON CONFLICT DO NOTHING
    RETURNING server_seq
    """
)
_FIND = text("SELECT payload_sha256, server_seq FROM cases.case_events WHERE event_id = :event_id")

# payload::text: without a declared type the asyncpg dialect hands jsonb back as a string.
_PAGE = text(
    """
    SELECT event_id, organization_id, device_id, device_seq, case_id, profile_id, type,
           schema_version, device_time, content_version, model_version, payload::text AS payload,
           payload_sha256, server_seq, received_at
    FROM cases.case_events
    WHERE server_seq > :after
      AND profile_id = ANY(CAST(:profiles AS uuid[]))
      AND device_id <> :device
    ORDER BY server_seq
    LIMIT :limit
    """
)


class SqlCaseEventRepository:
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def insert(self, event: CaseEventRecord) -> int | None:
        params = asdict(event) | {"payload": json.dumps(dict(event.payload))}
        return (await self._session.execute(_INSERT, params)).scalar_one_or_none()

    async def find(self, event_id: EventId) -> StoredEvent | None:
        row = (await self._session.execute(_FIND, {"event_id": event_id})).one_or_none()
        if row is None:
            return None
        return StoredEvent(payload_sha256=row.payload_sha256, server_seq=row.server_seq)

    async def page(
        self,
        *,
        after: int,
        profile_ids: Sequence[ProfileId],
        exclude_device: DeviceId,
        limit: int,
    ) -> list[PulledRecord]:
        rows = await self._session.execute(
            _PAGE,
            {
                "after": after,
                "profiles": list(profile_ids),
                "device": exclude_device,
                "limit": limit,
            },
        )
        return [
            PulledRecord(
                record=CaseEventRecord(
                    event_id=EventId(row.event_id),
                    case_id=CaseId(row.case_id),
                    profile_id=ProfileId(row.profile_id),
                    organization_id=OrganizationId(row.organization_id),
                    device_id=DeviceId(row.device_id),
                    device_seq=row.device_seq,
                    type=row.type,
                    schema_version=row.schema_version,
                    device_time=row.device_time,
                    content_version=row.content_version,
                    model_version=row.model_version,
                    payload=json.loads(row.payload),
                    payload_sha256=row.payload_sha256,
                ),
                server_seq=row.server_seq,
                received_at=row.received_at,
            )
            for row in rows
        ]
