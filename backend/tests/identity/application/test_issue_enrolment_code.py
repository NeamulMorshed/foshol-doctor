from datetime import timedelta
from uuid import uuid4

import pytest

from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.shared.domain.ids import OrganizationId


async def test_a_code_is_stored_only_as_its_hash(world, clock):
    org = OrganizationId(uuid4())

    issued = await IssueEnrolmentCode(uow_factory=world, clock=clock)(
        org, valid_for=timedelta(days=30), max_uses=50
    )

    assert world.codes_added == [(org, sha256_hex(issued.code), clock.now + timedelta(days=30), 50)]
    assert issued.expires_at == clock.now + timedelta(days=30)


async def test_a_code_needs_at_least_one_use(world, clock):
    with pytest.raises(ValueError, match="max_uses"):
        await IssueEnrolmentCode(uow_factory=world, clock=clock)(
            OrganizationId(uuid4()), max_uses=0
        )
