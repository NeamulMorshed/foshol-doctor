import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
PAYLOADS = CONTRACTS / "events/v1/payloads"
EVENTS = sorted((CONTRACTS / "fixtures/v1/events/valid").glob("*.json"))

# Every contract schema by its $id, so inference_recorded's $ref to the inference
# contract resolves (phase-2b Task 1).
REGISTRY = Registry().with_resources(
    (doc["$id"], Resource(contents=doc, specification=DRAFT202012))
    for doc in (json.loads(p.read_text()) for p in sorted(CONTRACTS.glob("**/*.schema.json")))
)


def validator(event_type: str) -> Draft202012Validator:
    schema = json.loads((PAYLOADS / f"{event_type}.schema.json").read_text())
    return Draft202012Validator(schema, registry=REGISTRY)


@pytest.mark.parametrize("path", sorted(PAYLOADS.glob("*.schema.json")), ids=lambda p: p.name)
def test_payload_schemas_are_well_formed(path):
    Draft202012Validator.check_schema(json.loads(path.read_text()))


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_valid_event_payloads_pass_their_frozen_payload_schema(path):
    event = json.loads(path.read_text())
    if not (PAYLOADS / f"{event['type']}.schema.json").exists():
        pytest.skip(f"{event['type']} payload not frozen yet")
    errors = list(validator(event["type"]).iter_errors(event["payload"]))
    assert not errors, errors[0].message


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_consent_events_use_the_profile_as_their_stream(path):
    event = json.loads(path.read_text())
    if event["type"].startswith("consent_"):
        assert event["case_id"] == event["profile_id"]


def test_every_frozen_payload_has_a_valid_fixture():
    frozen = {p.name.removesuffix(".schema.json") for p in PAYLOADS.glob("*.schema.json")}
    covered = {json.loads(p.read_text())["type"] for p in EVENTS}
    assert frozen <= covered, sorted(frozen - covered)


@pytest.mark.parametrize(
    ("event_type", "payload"),
    [
        ("incidence_recorded", {"skipped": False}),
        ("incidence_recorded", {"skipped": True, "plants_checked": 4}),
        ("incidence_recorded", {"skipped": False, "plants_checked": 5, "plants_affected": 1}),
        ("context_answered", {"kind": "question", "id": "spread_fast"}),
        ("context_answered", {"kind": "symptom", "id": "brown_spots", "answer": True}),
        ("outcome_recorded", {"outcome": "better", "treatment_id": "blb_standard"}),
        ("follow_up_scheduled", {"treatment_id": "blb_standard", "due_on": "8 Oct 2026"}),
        ("evidence_added", {"evidence_type": "leaf_closeup", "quality_weight": 0}),
        ("evidence_added", {"evidence_type": "leaf_closeup", "model_scores": {"scores": {}}}),
        ("inference_recorded", {"contract_version": "1.0.0"}),
        ("case_closed", {"reason": "done"}),
    ],
)
def test_malformed_phase_2b_payloads_are_refused(event_type, payload):
    assert list(validator(event_type).iter_errors(payload))
