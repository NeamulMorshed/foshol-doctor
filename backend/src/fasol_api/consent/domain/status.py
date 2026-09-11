from collections.abc import Iterable
from typing import Literal

ConsentKind = Literal["granted", "withdrawn"]

CONSENT_TYPES: dict[str, ConsentKind] = {
    "consent_granted": "granted",
    "consent_withdrawn": "withdrawn",
}


def is_consented(kinds: Iterable[ConsentKind]) -> bool:
    """Order-free on purpose: a withdrawal is final for the profile (decision P1a-4)."""
    seen = set(kinds)
    return "granted" in seen and "withdrawn" not in seen
