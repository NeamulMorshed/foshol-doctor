import asyncio
import json
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from fasol_api.main import create_app
from fasol_api.shared.infrastructure.settings import Settings

pytestmark = pytest.mark.integration

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
EVENT = json.loads((CONTRACTS / "fixtures/v1/events/valid/case_opened.json").read_text())
RESPONSE_SCHEMA = json.loads((CONTRACTS / "sync/v1/push-response.schema.json").read_text())
PULL_SCHEMA = json.loads((CONTRACTS / "sync/v1/pull-response.schema.json").read_text())


def _hand_over(profile, device) -> None:
    """What the Phase 2 handover code will do: move a profile to another device."""

    async def run() -> None:
        engine = create_async_engine(Settings(_env_file=None).migration_database_url)
        try:
            async with engine.begin() as conn:
                await conn.execute(
                    text(
                        "UPDATE identity.device_profiles SET device_id = :d WHERE profile_id = :p"
                    ),
                    {"d": device, "p": profile},
                )
        finally:
            await engine.dispose()

    asyncio.run(run())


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


def test_a_second_device_pushing_for_a_claimed_profile_is_told_to_retry_later():
    org, profile, first, second = uuid4(), uuid4(), uuid4(), uuid4()
    with TestClient(create_app()) as client:
        for device in (first, second):
            response = client.post(
                "/v1/sync/push",
                json={"device_id": str(device), "events": [_event_for(device, org, profile)]},
                headers=_headers(device, org),
            )
    [rejected] = response.json()["rejected"]
    assert (rejected["reason"], rejected["retryable"]) == ("profile_claimed", True)


def test_pull_gives_a_new_owner_the_old_devices_events_and_never_echoes_them():
    org, profile, first, second = uuid4(), uuid4(), uuid4(), uuid4()
    with TestClient(create_app()) as client:
        pushed = client.post(
            "/v1/sync/push",
            json={"device_id": str(first), "events": [_event_for(first, org, profile)]},
            headers=_headers(first, org),
        )
        seq = pushed.json()["accepted"][0]["server_seq"]
        own = client.get("/v1/sync/pull", params={"cursor": seq - 1}, headers=_headers(first, org))
        _hand_over(profile, second)
        handed = client.get(
            "/v1/sync/pull", params={"cursor": seq - 1}, headers=_headers(second, org)
        )

    assert own.json()["events"] == []
    body = handed.json()
    Draft202012Validator(PULL_SCHEMA).validate(body)
    assert [e["server_seq"] for e in body["events"]] == [seq]
    assert (body["next_cursor"], body["has_more"]) == (seq, False)
    assert body["events"][0]["payload_sha256"] == EVENT["payload_sha256"]


def test_pull_rejects_a_limit_above_500():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.get("/v1/sync/pull", params={"limit": 501}, headers=_headers(device, org))
    assert response.status_code == 422
