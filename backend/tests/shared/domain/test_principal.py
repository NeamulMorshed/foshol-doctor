from dataclasses import FrozenInstanceError
from uuid import uuid4

import pytest

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext


def test_a_device_context_is_immutable():
    ctx = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))
    with pytest.raises(FrozenInstanceError):
        ctx.device_id = DeviceId(uuid4())


def test_device_contexts_compare_by_value():
    device, org = DeviceId(uuid4()), OrganizationId(uuid4())
    assert DeviceContext(device, org) == DeviceContext(device, org)
