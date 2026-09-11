import asyncio
import base64
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import Settings


class DeviceKey:
    def __init__(self) -> None:
        self._private = ec.generate_private_key(ec.SECP256R1())
        self.device_id = uuid4()
        self.public_b64 = base64.b64encode(
            self._private.public_key().public_bytes(
                serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
            )
        ).decode()

    def sign_b64(self, message: str) -> str:
        return base64.b64encode(
            self._private.sign(message.encode(), ec.ECDSA(hashes.SHA256()))
        ).decode()


@pytest.fixture
def device_key() -> DeviceKey:
    return DeviceKey()


@pytest.fixture
def issue_code():
    """Sync, because TestClient tests are sync: its own engine on its own loop."""

    def issue(organization_id, max_uses: int = 5) -> str:
        async def run() -> str:
            engine = create_async_engine(Settings(_env_file=None).database_url)
            try:
                factory = async_sessionmaker(engine, expire_on_commit=False)
                issued = await IssueEnrolmentCode(
                    uow_factory=lambda org: SqlIdentityUnitOfWork(factory, org)
                )(OrganizationId(organization_id), max_uses=max_uses)
                return issued.code
            finally:
                await engine.dispose()

        return asyncio.run(run())

    return issue
