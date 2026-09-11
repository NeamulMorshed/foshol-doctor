import json
import re
from collections.abc import Awaitable, Callable, Mapping
from dataclasses import dataclass
from typing import Any

from fasol_api.shared.domain.ids import OrganizationId

_TOPIC = re.compile(r"[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*")


@dataclass(frozen=True)
class IntegrationEvent:
    """A fact one module announces to the others (amendment-01 rev 2 §4.3).

    Payloads carry identifiers and versions only, never farmer personal data.
    """

    topic: str
    organization_id: OrganizationId
    payload: Mapping[str, Any]

    def __post_init__(self) -> None:
        if not _TOPIC.fullmatch(self.topic):
            raise ValueError(f"topic {self.topic!r} must be <module>.<event_name>")
        try:
            json.dumps(self.payload)
        except TypeError as error:
            raise ValueError("payload must be JSON-serialisable") from error


@dataclass(frozen=True)
class OutboxMessage:
    id: int
    topic: str
    organization_id: OrganizationId
    payload: Mapping[str, Any]


Subscriber = Callable[[OutboxMessage], Awaitable[None]]
