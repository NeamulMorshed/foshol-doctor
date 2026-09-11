from datetime import UTC, datetime
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.cases.application.ingest_events import IngestEvents
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.identity.application.profile_memberships import ProfileMemberships
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.main import build_subscribers
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.dispatcher import dispatch_pending

pytestmark = pytest.mark.integration

HASHES = {
    "consent_granted": "669ab576b0b226d557b4d850f73cf3ce76df497e2b335fac135ca330f1607065",
    "consent_withdrawn": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
}
PAYLOADS = {"consent_granted": {"consent_text_version": "bn-2026-09-v1"}, "consent_withdrawn": {}}


def consent_event(principal, profile, seq, event_type) -> CaseEventRecord:
    return CaseEventRecord(
        event_id=EventId(uuid4()),
        case_id=CaseId(profile),
        profile_id=profile,
        organization_id=principal.organization_id,
        device_id=principal.device_id,
        device_seq=seq,
        type=event_type,
        schema_version=1,
        device_time=datetime.now(UTC),
        content_version="fixture-rice@0.1.0",
        model_version=None,
        payload=PAYLOADS[event_type],
        payload_sha256=HASHES[event_type],
    )


async def test_a_pushed_withdrawal_reaches_the_ledger_and_is_announced_once(
    session_factory, worker_factory
):
    principal = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))
    profile = ProfileId(uuid4())
    ingest = IngestEvents(
        uow_factory=lambda org: SqlUnitOfWork(session_factory, org),
        profiles=ProfileMemberships(
            uow_factory=lambda org: SqlIdentityUnitOfWork(session_factory, org)
        ),
    )

    result = await ingest(
        principal,
        [
            consent_event(principal, profile, 1, "consent_granted"),
            consent_event(principal, profile, 2, "consent_withdrawn"),
        ],
    )
    assert not result.rejected
    await dispatch_pending(worker_factory, build_subscribers(session_factory))
    await dispatch_pending(worker_factory, build_subscribers(session_factory))

    async with SqlConsentUnitOfWork(session_factory, principal.organization_id) as uow:
        assert await uow.ledger.kinds_for(profile) == ["granted", "withdrawn"]
    async with worker_factory() as session:
        announced = (
            await session.execute(
                text(
                    "SELECT count(*) FROM messaging.outbox "
                    "WHERE topic = 'consent.withdrawn' AND payload->>'profile_id' = :p"
                ),
                {"p": str(profile)},
            )
        ).scalar_one()
    assert announced == 1
