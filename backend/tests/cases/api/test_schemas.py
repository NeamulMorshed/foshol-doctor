import json
from pathlib import Path
from uuid import uuid4

import pytest
from pydantic import ValidationError

from fasol_api.cases.api.schemas import EventEnvelope, PushRequest

EVENTS = Path(__file__).resolve().parents[4] / "contracts" / "fixtures" / "v1" / "events"


@pytest.mark.parametrize("path", sorted((EVENTS / "valid").glob("*.json")), ids=lambda p: p.name)
def test_contract_valid_events_parse(path):
    EventEnvelope.model_validate_json(path.read_text())


@pytest.mark.parametrize("path", sorted((EVENTS / "invalid").glob("*.json")), ids=lambda p: p.name)
def test_contract_invalid_events_are_rejected(path):
    with pytest.raises(ValidationError):
        EventEnvelope.model_validate_json(path.read_text())


def _event() -> dict:
    return json.loads((EVENTS / "valid" / "case_opened.json").read_text())


def test_push_request_rejects_an_empty_batch():
    with pytest.raises(ValidationError):
        PushRequest.model_validate({"device_id": str(uuid4()), "events": []})


def test_push_request_rejects_more_than_200_events():
    with pytest.raises(ValidationError):
        PushRequest.model_validate({"device_id": str(uuid4()), "events": [_event()] * 201})
