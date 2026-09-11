from datetime import UTC, datetime, timedelta
from uuid import uuid4

from fasol_api.identity.domain.device import Device, issue_pair
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

NOW = datetime(2026, 9, 28, 8, tzinfo=UTC)


def test_issue_pair_stores_only_hashes_with_their_lifetimes():
    device = Device(DeviceId(uuid4()), OrganizationId(uuid4()), b"key")
    family = uuid4()

    pair, rows = issue_pair(device, family, NOW, timedelta(hours=1), timedelta(days=90))

    access, refresh = rows
    assert (access.kind, refresh.kind) == ("access", "refresh")
    assert access.token_sha256 == sha256_hex(pair.access_token)
    assert refresh.token_sha256 == sha256_hex(pair.refresh_token)
    assert pair.access_token not in {access.token_sha256, refresh.token_sha256}
    assert (access.expires_at, refresh.expires_at) == (
        NOW + timedelta(hours=1),
        NOW + timedelta(days=90),
    )
    assert {access.family_id, refresh.family_id} == {family}
    assert pair.organization_id == device.organization_id
