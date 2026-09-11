from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolDevice
from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.application.refresh_tokens import RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.identity.infrastructure.integrity import (
    LOCAL_INTEGRITY_TOKEN,
    LocalIntegrityVerifier,
)
from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

pytestmark = pytest.mark.integration


async def test_enrol_refresh_and_authenticate_against_postgres(session_factory):
    org = OrganizationId(uuid4())

    def uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)

    issued = await IssueEnrolmentCode(uow_factory=uow)(org)
    private = ec.generate_private_key(ec.SECP256R1())
    public_der = private.public_key().public_bytes(
        serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
    )
    device_id = DeviceId(uuid4())

    pair = await EnrolDevice(
        codes=SqlEnrolmentRedemption(session_factory),
        uow_factory=uow,
        integrity=LocalIntegrityVerifier(),
        signatures=EcdsaP256Signatures(),
    )(EnrolCommand(device_id, org, public_der, issued.code, LOCAL_INTEGRITY_TOKEN))
    assert isinstance(pair, TokenPair)

    signature = private.sign(pair.refresh_token.encode(), ec.ECDSA(hashes.SHA256()))
    rotated = await RefreshTokens(
        lookup=SqlTokenLookup(session_factory), uow_factory=uow, signatures=EcdsaP256Signatures()
    )(pair.refresh_token, signature)
    assert isinstance(rotated, TokenPair)

    ctx = await AuthenticateDevice(lookup=SqlTokenLookup(session_factory))(rotated.access_token)
    assert (ctx.device_id, ctx.organization_id) == (device_id, org)
