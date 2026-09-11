from dataclasses import replace
from uuid import uuid4

from fasol_api.shared.domain.ids import CaseId, DeviceId, OrganizationId


def test_an_event_is_pushed_by_the_device_and_organisation_it_names(principal, make_record):
    assert make_record(1).pushed_by(principal)


def test_an_event_naming_another_organisation_is_not_pushed_by_this_device(principal, make_record):
    assert not make_record(1, org=OrganizationId(uuid4())).pushed_by(principal)


def test_an_event_naming_another_device_is_not_pushed_by_this_device(principal, make_record):
    assert not make_record(1, device=DeviceId(uuid4())).pushed_by(principal)


def test_a_consent_event_must_use_its_profile_as_its_stream(make_record):
    record = replace(make_record(1), type="consent_granted")
    assert not record.is_well_formed()
    assert replace(record, case_id=CaseId(record.profile_id)).is_well_formed()


def test_other_events_are_well_formed_with_any_case(make_record):
    assert make_record(1).is_well_formed()
