from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.shared.infrastructure.db import org_session

pytestmark = pytest.mark.integration


async def test_org_session_scopes_row_level_security_to_the_organisation(session_factory):
    org = uuid4()
    async with org_session(session_factory, org) as session:
        value = (
            await session.execute(text("SELECT current_setting('app.organization_id', true)"))
        ).scalar_one()
    assert value == str(org)


async def test_organisation_setting_ends_with_the_transaction(session_factory):
    async with org_session(session_factory, uuid4()):
        pass
    async with session_factory() as session:
        value = (
            await session.execute(text("SELECT current_setting('app.organization_id', true)"))
        ).scalar_one()
    assert value in (None, "")
