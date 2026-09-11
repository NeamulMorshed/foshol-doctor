from uuid import uuid4

import pytest

from fasol_api.media.service import MAX_UPLOAD_BYTES, MediaHooks
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))


async def authenticate(token):
    return DEVICE if token == "good-token" else None  # noqa: S105 -- not a password, a test fixture


class FakeRepository:
    def __init__(self) -> None:
        self.recorded = []

    async def record(self, obj):
        self.recorded.append(obj)


@pytest.fixture
def repository() -> FakeRepository:
    return FakeRepository()


@pytest.fixture
def hooks(repository) -> MediaHooks:
    return MediaHooks(authenticate=authenticate, repository=repository)


async def test_pre_create_keys_the_upload_by_evidence_id_and_sets_who_uploaded(hooks):
    evidence = uuid4()

    decision = await hooks.pre_create(
        authorization="Bearer good-token",
        metadata={"evidence_id": str(evidence), "organization_id": "forged"},
        size=1024,
    )

    assert decision.reject is False
    assert decision.upload_id == str(evidence)
    assert decision.metadata == {
        "evidence_id": str(evidence),
        "organization_id": str(DEVICE.organization_id),
        "device_id": str(DEVICE.device_id),
    }


@pytest.mark.parametrize(
    ("authorization", "metadata", "size", "status"),
    [
        (None, {"evidence_id": str(uuid4())}, 10, 401),
        ("Bearer bad-token", {"evidence_id": str(uuid4())}, 10, 401),
        ("Bearer good-token", {}, 10, 400),
        ("Bearer good-token", {"evidence_id": "not-a-uuid"}, 10, 400),
        ("Bearer good-token", {"evidence_id": str(uuid4())}, MAX_UPLOAD_BYTES + 1, 413),
        ("Bearer good-token", {"evidence_id": str(uuid4())}, None, 413),
    ],
)
async def test_pre_create_rejects(hooks, authorization, metadata, size, status):
    decision = await hooks.pre_create(authorization=authorization, metadata=metadata, size=size)
    assert (decision.reject, decision.status) == (True, status)


async def test_post_finish_records_the_object_from_the_server_set_metadata(hooks, repository):
    evidence = uuid4()
    metadata = {
        "evidence_id": str(evidence),
        "organization_id": str(DEVICE.organization_id),
        "device_id": str(DEVICE.device_id),
    }

    await hooks.post_finish(metadata=metadata, size=1024, storage_key=f"{evidence}")

    [obj] = repository.recorded
    assert (obj.evidence_id, obj.organization_id, obj.device_id) == (
        evidence, DEVICE.organization_id, DEVICE.device_id,
    )  # fmt: skip
    assert (obj.size_bytes, obj.storage_key) == (1024, str(evidence))
