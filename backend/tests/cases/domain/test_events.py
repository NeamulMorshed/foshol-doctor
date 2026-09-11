from uuid import uuid4

from fasol_api.shared.domain.ids import DeviceId, OrganizationId


def test_an_event_is_pushed_by_the_device_and_organisation_it_names(principal, make_record):
    assert make_record(1).pushed_by(principal)


def test_an_event_naming_another_organisation_is_not_pushed_by_this_device(principal, make_record):
    assert not make_record(1, org=OrganizationId(uuid4())).pushed_by(principal)


def test_an_event_naming_another_device_is_not_pushed_by_this_device(principal, make_record):
    assert not make_record(1, device=DeviceId(uuid4())).pushed_by(principal)
