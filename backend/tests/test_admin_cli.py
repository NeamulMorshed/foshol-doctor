import asyncio
from uuid import uuid4

import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.admin_cli import main
from fasol_api.identity.domain.tokens import CODE_ALPHABET, sha256_hex
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption
from fasol_api.shared.infrastructure.settings import Settings

pytestmark = pytest.mark.integration


def test_the_cli_prints_one_code_that_redeems_to_its_organisation(capsys):
    org = uuid4()

    main(["--organization-id", str(org), "--max-uses", "1"])

    code = capsys.readouterr().out.strip()
    assert len(code) == 10 and set(code) <= set(CODE_ALPHABET)

    async def redeem():
        engine = create_async_engine(Settings(_env_file=None).database_url)
        try:
            factory = async_sessionmaker(engine, expire_on_commit=False)
            return await SqlEnrolmentRedemption(factory).redeem(sha256_hex(code))
        finally:
            await engine.dispose()

    assert asyncio.run(redeem()) == org
