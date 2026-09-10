from uuid import uuid4

import pytest

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import IntegrationEvent

ORG = OrganizationId(uuid4())


def test_an_integration_event_carries_a_json_payload():
    event = IntegrationEvent(topic="cases.event_accepted", organization_id=ORG, payload={"n": 1})
    assert event.payload == {"n": 1}


def test_a_payload_that_is_not_json_is_rejected():
    with pytest.raises(ValueError, match="JSON"):
        IntegrationEvent(topic="cases.event_accepted", organization_id=ORG, payload={"id": uuid4()})


@pytest.mark.parametrize("topic", ["", "cases", "Cases.Accepted", "cases.event accepted"])
def test_a_topic_is_module_dot_name(topic):
    with pytest.raises(ValueError, match="topic"):
        IntegrationEvent(topic=topic, organization_id=ORG, payload={})
