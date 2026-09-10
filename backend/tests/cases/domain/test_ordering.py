import json
from pathlib import Path

import pytest

from fasol_api.cases.domain.ordering import OrderKey, order_for_projection

MERGE = json.loads(
    (Path(__file__).resolve().parents[4] / "contracts/fixtures/v1/ordering/merge.json").read_text()
)


@pytest.mark.parametrize("case", MERGE["cases"], ids=lambda c: f"{len(c['events'])}-events")
def test_contract_ordering_case(case):
    keys = [OrderKey(e["event_id"], e["server_seq"], e["device_seq"]) for e in case["events"]]
    assert [k.event_id for k in order_for_projection(keys)] == case["expected_order"]


def test_event_without_any_sequence_is_rejected():
    with pytest.raises(ValueError, match="neither"):
        order_for_projection([OrderKey("x", None, None)])
