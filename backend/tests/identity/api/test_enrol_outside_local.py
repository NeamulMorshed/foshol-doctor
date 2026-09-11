from uuid import uuid4

from fastapi.testclient import TestClient

from fasol_api.main import create_app
from fasol_api.shared.infrastructure.settings import Settings


def test_enrolment_fails_closed_until_play_integrity_is_configured():
    app = create_app(
        Settings(
            _env_file=None,
            env="staging",
            tusd_hook_token="something-real",  # noqa: S106 -- not a secret, a test fixture
        )
    )
    with TestClient(app) as client:
        response = client.post(
            "/v1/devices/enrol",
            json={
                "device_id": str(uuid4()),
                "organization_id": str(uuid4()),
                "public_key": "AA==",
                "enrolment_code": "ABCDEFGH23",
                "integrity_token": "local-dev",
            },
        )
    assert (response.status_code, response.json()["detail"]) == (403, "integrity_failed")
