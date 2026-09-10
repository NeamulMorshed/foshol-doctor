from datetime import UTC, datetime
from uuid import uuid4

import pytest

from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext


@pytest.fixture
def principal() -> DeviceContext:
    return DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))


@pytest.fixture
def make_record(principal):
    def make(
        seq: int,
        *,
        sha: str = "a" * 64,
        org: OrganizationId | None = None,
        device: DeviceId | None = None,
    ) -> CaseEventRecord:
        return CaseEventRecord(
            event_id=EventId(uuid4()),
            case_id=CaseId(uuid4()),
            profile_id=ProfileId(uuid4()),
            organization_id=org or principal.organization_id,
            device_id=device or principal.device_id,
            device_seq=seq,
            type="case_opened",
            schema_version=1,
            device_time=datetime.now(UTC),
            content_version="fixture-rice@0.1.0",
            model_version=None,
            payload={"crop_id": "rice"},
            payload_sha256=sha,
        )

    return make
