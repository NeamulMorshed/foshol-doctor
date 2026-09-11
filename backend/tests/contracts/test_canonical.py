import hashlib
import json
from pathlib import Path

import pytest

FIXTURES = Path(__file__).resolve().parents[3] / "contracts" / "fixtures" / "v1"
VECTORS = json.loads((FIXTURES / "canonical" / "vectors.json").read_text())["vectors"]


def canonical(payload: dict) -> str:
    return json.dumps(payload, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


@pytest.mark.parametrize("vector", VECTORS, ids=lambda v: v["canonical"])
def test_canonical_form_and_hash(vector):
    text = canonical(vector["payload"])
    assert text == vector["canonical"]
    assert hashlib.sha256(text.encode()).hexdigest() == vector["sha256"]


@pytest.mark.parametrize(
    "path", sorted((FIXTURES / "events" / "valid").glob("*.json")), ids=lambda p: p.name
)
def test_valid_event_fixtures_carry_their_canonical_payload_hash(path):
    event = json.loads(path.read_text())
    digest = hashlib.sha256(canonical(event["payload"]).encode()).hexdigest()
    assert digest == event["payload_sha256"]
