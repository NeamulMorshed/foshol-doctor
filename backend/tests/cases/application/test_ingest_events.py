from dataclasses import replace
from uuid import uuid4

from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED
from fasol_api.shared.domain.ids import DeviceId, OrganizationId


async def test_new_events_are_accepted_with_increasing_server_seq(ingest, principal, make_record):
    result = await ingest(principal, [make_record(1), make_record(2)])
    assert not result.rejected
    assert [a.duplicate for a in result.accepted] == [False, False]
    assert result.accepted[0].server_seq < result.accepted[1].server_seq


async def test_repushing_the_same_event_is_idempotent(ingest, principal, make_record):
    event = make_record(1)
    first = await ingest(principal, [event])
    second = await ingest(principal, [event])
    assert second.accepted[0].duplicate is True
    assert second.accepted[0].server_seq == first.accepted[0].server_seq


async def test_same_id_with_a_different_payload_is_a_permanent_conflict(
    ingest, principal, make_record
):
    event = make_record(1)
    await ingest(principal, [event])
    result = await ingest(principal, [replace(event, payload_sha256="b" * 64)])
    assert (result.rejected[0].reason, result.rejected[0].retryable) == ("conflict", False)


async def test_reusing_a_device_seq_is_rejected(ingest, principal, make_record):
    await ingest(principal, [make_record(1)])
    result = await ingest(principal, [make_record(1)])
    assert (result.rejected[0].reason, result.rejected[0].retryable) == ("seq_conflict", False)


async def test_events_for_another_organisation_or_device_are_forbidden(
    ingest, principal, make_record
):
    result = await ingest(
        principal,
        [make_record(1, org=OrganizationId(uuid4())), make_record(2, device=DeviceId(uuid4()))],
    )
    assert [r.reason for r in result.rejected] == ["forbidden", "forbidden"]
    assert not result.accepted


async def test_each_newly_accepted_event_publishes_one_integration_event(
    ingest, uow, principal, make_record
):
    event = make_record(1)
    result = await ingest(principal, [event])
    [published] = uow.published
    assert published.topic == EVENT_ACCEPTED
    assert published.organization_id == principal.organization_id
    # Identifiers and versions only: never the farmer's payload (amendment-01 §4.3).
    assert published.payload == {
        "event_id": str(event.event_id),
        "case_id": str(event.case_id),
        "profile_id": str(event.profile_id),
        "device_id": str(event.device_id),
        "type": "case_opened",
        "server_seq": result.accepted[0].server_seq,
    }


async def test_duplicates_and_rejections_publish_nothing(ingest, uow, principal, make_record):
    event = make_record(1)
    await ingest(principal, [event])
    uow.published.clear()
    await ingest(
        principal,
        [
            event,
            replace(event, payload_sha256="b" * 64),
            make_record(2, org=OrganizationId(uuid4())),
        ],
    )
    assert uow.published == []


async def test_the_unit_of_work_opens_for_the_pushing_organisation(
    ingest, uow, principal, make_record
):
    await ingest(principal, [make_record(1)])
    assert uow.opened_for == [principal.organization_id]


async def test_pushing_a_new_profile_claims_it_for_the_device(
    ingest, profiles, principal, make_record
):
    event = make_record(1)
    await ingest(principal, [event])
    assert profiles.owners[event.profile_id] == principal.device_id


async def test_a_profile_claimed_by_another_device_is_retryable(
    ingest, profiles, uow, principal, make_record
):
    # Transient: Phase 2 handover moves the claim, and then the same push succeeds.
    event = make_record(1)
    profiles.owners[event.profile_id] = DeviceId(uuid4())

    result = await ingest(principal, [event])

    assert [(r.reason, r.retryable) for r in result.rejected] == [("profile_claimed", True)]
    assert uow.case_events.rows == {}


async def test_ingest_holds_the_organisation_write_lock(ingest, uow, principal, make_record):
    await ingest(principal, [make_record(1)])
    assert uow.locks == 1


async def test_a_consent_event_outside_its_profile_stream_is_invalid(
    ingest, principal, make_record
):
    record = replace(make_record(1), type="consent_withdrawn", payload={})

    result = await ingest(principal, [record])

    assert [(r.reason, r.retryable) for r in result.rejected] == [("invalid", False)]
