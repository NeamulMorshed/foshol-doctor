from uuid import uuid4

from fasol_api.consent.application.record_consent_event import CONSENT_WITHDRAWN


async def test_a_grant_is_recorded_and_publishes_nothing(record, uow, accepted, org):
    profile = uuid4()

    await record(accepted("consent_granted", profile))

    assert [e.kind for e in uow.ledger.entries.values()] == ["granted"]
    assert uow.published == []
    assert uow.opened_for == [org]


async def test_the_first_withdrawal_publishes_consent_withdrawn_with_ids_only(
    record, uow, accepted, org
):
    profile = uuid4()
    await record(accepted("consent_granted", profile))

    await record(accepted("consent_withdrawn", profile))

    [published] = uow.published
    assert (published.topic, published.organization_id) == (CONSENT_WITHDRAWN, org)
    assert published.payload == {"profile_id": str(profile)}


async def test_redelivery_and_a_second_withdrawal_publish_nothing_more(record, uow, accepted):
    profile = uuid4()
    first = accepted("consent_withdrawn", profile)

    await record(first)
    await record(first)
    await record(accepted("consent_withdrawn", profile))

    assert len(uow.published) == 1
    assert len(uow.ledger.entries) == 2


async def test_other_event_types_are_ignored(record, uow, accepted):
    await record(accepted("case_opened", uuid4()))

    assert uow.opened_for == []
