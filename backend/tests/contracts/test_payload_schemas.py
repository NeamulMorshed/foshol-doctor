import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
PAYLOADS = CONTRACTS / "events/v1/payloads"
EVENTS = sorted((CONTRACTS / "fixtures/v1/events/valid").glob("*.json"))


@pytest.mark.parametrize("path", sorted(PAYLOADS.glob("*.schema.json")), ids=lambda p: p.name)
def test_payload_schemas_are_well_formed(path):
    Draft202012Validator.check_schema(json.loads(path.read_text()))


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_valid_event_payloads_pass_their_frozen_payload_schema(path):
    event = json.loads(path.read_text())
    schema = PAYLOADS / f"{event['type']}.schema.json"
    if not schema.exists():
        pytest.skip(f"{event['type']} payload not frozen yet")
    validator = Draft202012Validator(json.loads(schema.read_text()))
    errors = list(validator.iter_errors(event["payload"]))
    assert not errors, errors[0].message


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_consent_events_use_the_profile_as_their_stream(path):
    event = json.loads(path.read_text())
    if event["type"].startswith("consent_"):
        assert event["case_id"] == event["profile_id"]
