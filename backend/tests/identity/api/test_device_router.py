import json
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.main import create_app

pytestmark = pytest.mark.integration

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
TOKENS = Draft202012Validator(
    json.loads((CONTRACTS / "identity/v1/token-response.schema.json").read_text())
)
EVENT = json.loads((CONTRACTS / "fixtures/v1/events/valid/case_opened.json").read_text())


def enrol(client, key, org, code):
    return client.post(
        "/v1/devices/enrol",
        json={
            "device_id": str(key.device_id),
            "organization_id": str(org),
            "public_key": key.public_b64,
            "enrolment_code": code,
            "integrity_token": "local-dev",
        },
    )


def test_an_enrolled_device_pushes_with_its_bearer_token(device_key, issue_code):
    org = uuid4()
    with TestClient(create_app()) as client:
        tokens = enrol(client, device_key, org, issue_code(org)).json()
        TOKENS.validate(tokens)
        # A fresh profile per run: from Task 5, a profile belongs to the first device
        # that pushes it.
        event = EVENT | {
            "event_id": str(uuid4()),
            "profile_id": str(uuid4()),
            "device_id": str(device_key.device_id),
            "organization_id": str(org),
        }
        pushed = client.post(
            "/v1/sync/push",
            json={"device_id": str(device_key.device_id), "events": [event]},
            headers={"Authorization": f"Bearer {tokens['access_token']}"},
        )
    assert pushed.status_code == 200
    assert pushed.json()["accepted"][0]["duplicate"] is False


def test_a_signed_refresh_rotates_and_a_replay_is_refused(device_key, issue_code):
    org = uuid4()
    with TestClient(create_app()) as client:
        tokens = enrol(client, device_key, org, issue_code(org)).json()
        body = {
            "refresh_token": tokens["refresh_token"],
            "signature": device_key.sign_b64(tokens["refresh_token"]),
        }
        rotated = client.post("/v1/auth/refresh", json=body)
        replay = client.post("/v1/auth/refresh", json=body)
    assert rotated.status_code == 200
    TOKENS.validate(rotated.json())
    assert (replay.status_code, replay.json()["detail"]) == (401, "reused")


def test_a_wrong_code_or_organisation_is_refused(device_key, issue_code):
    org = uuid4()
    code = issue_code(org)
    with TestClient(create_app()) as client:
        wrong_code = enrol(client, device_key, org, "NOSUCHCODE")
        wrong_org = enrol(client, device_key, uuid4(), code)
    assert (wrong_code.status_code, wrong_code.json()["detail"]) == (403, "invalid_code")
    assert (wrong_org.status_code, wrong_org.json()["detail"]) == (403, "organization_mismatch")


def test_an_unknown_bearer_token_is_unauthorised():
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(uuid4()), "events": [EVENT]},
            headers={"Authorization": "Bearer not-a-token"},
        )
    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"
