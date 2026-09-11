import json
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.main import create_app

pytestmark = pytest.mark.integration

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
EVENT = json.loads((CONTRACTS / "fixtures/v1/events/valid/case_opened.json").read_text())
RESPONSE_SCHEMA = json.loads((CONTRACTS / "sync/v1/push-response.schema.json").read_text())


def _event_for(device, org, profile=None) -> dict:
    # A fresh profile by default: a profile belongs to the first device that pushes it.
    return EVENT | {
        "event_id": str(uuid4()),
        "profile_id": str(profile or uuid4()),
        "device_id": str(device),
        "organization_id": str(org),
    }


def _headers(device, org) -> dict[str, str]:
    return {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}


def test_push_accepts_a_contract_event_and_answers_in_contract_shape():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(device), "events": [_event_for(device, org)]},
            headers=_headers(device, org),
        )
    assert response.status_code == 200
    Draft202012Validator(RESPONSE_SCHEMA).validate(response.json())
    assert response.json()["accepted"][0]["duplicate"] is False


def test_body_device_must_match_the_authenticated_device():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(uuid4()), "events": [_event_for(device, org)]},
            headers=_headers(device, org),
        )
    assert response.status_code == 403


def test_push_without_device_headers_is_unauthorised():
    with TestClient(create_app()) as client:
        response = client.post("/v1/sync/push", json={"device_id": str(uuid4()), "events": [EVENT]})
    assert response.status_code == 401


def test_a_second_device_cannot_push_for_a_profile_the_first_owns():
    org, profile, first, second = uuid4(), uuid4(), uuid4(), uuid4()
    with TestClient(create_app()) as client:
        for device in (first, second):
            response = client.post(
                "/v1/sync/push",
                json={"device_id": str(device), "events": [_event_for(device, org, profile)]},
                headers=_headers(device, org),
            )
    assert response.json()["rejected"][0]["reason"] == "forbidden"
