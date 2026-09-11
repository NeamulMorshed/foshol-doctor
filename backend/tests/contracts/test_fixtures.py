import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
FIXTURES = CONTRACTS / "fixtures" / "v1"
SCHEMAS = {
    "events": CONTRACTS / "events/v1/event-envelope.schema.json",
    "inference": CONTRACTS / "inference/v1/inference-result.schema.json",
    "push-response": CONTRACTS / "sync/v1/push-response.schema.json",
    "pull-response": CONTRACTS / "sync/v1/pull-response.schema.json",
    "token-response": CONTRACTS / "identity/v1/token-response.schema.json",
}


def _validator(path: Path) -> Draft202012Validator:
    schema = json.loads(path.read_text())
    Draft202012Validator.check_schema(schema)
    return Draft202012Validator(schema, format_checker=Draft202012Validator.FORMAT_CHECKER)


def _cases(validity: str) -> list[tuple[str, Path]]:
    return [
        (kind, p) for kind in SCHEMAS for p in sorted((FIXTURES / kind / validity).glob("*.json"))
    ]


def test_every_schema_has_valid_and_invalid_fixtures():
    for kind in SCHEMAS:
        assert list((FIXTURES / kind / "valid").glob("*.json")), f"{kind}: no valid fixtures"
        assert list((FIXTURES / kind / "invalid").glob("*.json")), f"{kind}: no invalid fixtures"


def test_push_request_schema_is_well_formed():
    _validator(CONTRACTS / "sync/v1/push-request.schema.json")


@pytest.mark.parametrize("name", ["enrol-request", "refresh-request"])
def test_identity_request_schemas_are_well_formed(name):
    _validator(CONTRACTS / f"identity/v1/{name}.schema.json")


@pytest.mark.parametrize(("kind", "path"), _cases("valid"), ids=lambda v: getattr(v, "name", v))
def test_valid_fixture_passes_its_schema(kind, path):
    errors = list(_validator(SCHEMAS[kind]).iter_errors(json.loads(path.read_text())))
    assert not errors, errors[0].message


@pytest.mark.parametrize(("kind", "path"), _cases("invalid"), ids=lambda v: getattr(v, "name", v))
def test_invalid_fixture_is_rejected_by_its_schema(kind, path):
    assert list(_validator(SCHEMAS[kind]).iter_errors(json.loads(path.read_text())))
