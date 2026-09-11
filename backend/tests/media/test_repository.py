from uuid import uuid4

import pytest

from fasol_api.media.repository import MediaObject, SqlMediaRepository
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

pytestmark = pytest.mark.integration


async def test_an_object_is_recorded_once_and_visible_only_to_its_organisation(session_factory):
    repository = SqlMediaRepository(session_factory)
    obj = MediaObject(uuid4(), OrganizationId(uuid4()), DeviceId(uuid4()), 1024, "key")

    await repository.record(obj)
    await repository.record(obj)

    assert await repository.get(obj.organization_id, obj.evidence_id) == obj
    assert await repository.get(OrganizationId(uuid4()), obj.evidence_id) is None
