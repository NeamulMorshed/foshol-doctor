from datetime import UTC, datetime
from uuid import uuid4

from fasol_api.identity.application.ports import ResolvedToken
from fasol_api.shared.domain.ids import DeviceId, OrganizationId


def test_resolved_token_is_a_plain_value_object():
    resolved = ResolvedToken(
        device_id=DeviceId(uuid4()),
        organization_id=OrganizationId(uuid4()),
        family_id=uuid4(),
        expires_at=datetime(2026, 1, 1, tzinfo=UTC),
        used=False,
        revoked=False,
        device_revoked=False,
    )
    assert (resolved.used, resolved.revoked, resolved.device_revoked) == (False, False, False)
