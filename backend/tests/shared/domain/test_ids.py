from uuid import uuid4

from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId


def test_identifiers_are_plain_uuids_at_runtime():
    raw = uuid4()
    for identifier in (OrganizationId, DeviceId, ProfileId, CaseId, EventId):
        assert identifier(raw) == raw
        assert type(identifier(raw)) is type(raw)
