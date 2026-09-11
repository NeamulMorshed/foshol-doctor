import base64
from uuid import uuid4

import pytest
from pydantic import ValidationError

from fasol_api.identity.api.schemas import EnrolRequest, RefreshRequest


def test_the_public_key_arrives_as_base64_and_parses_to_bytes():
    body = EnrolRequest.model_validate(
        {
            "device_id": str(uuid4()),
            "organization_id": str(uuid4()),
            "public_key": base64.b64encode(b"der").decode(),
            "enrolment_code": "ABCDEFGH23",
            "integrity_token": "local-dev",
        }
    )
    assert body.public_key == b"der"


def test_unknown_fields_are_rejected():
    with pytest.raises(ValidationError):
        RefreshRequest.model_validate(
            {"refresh_token": "x" * 43, "signature": "AA==", "device_id": str(uuid4())}
        )
