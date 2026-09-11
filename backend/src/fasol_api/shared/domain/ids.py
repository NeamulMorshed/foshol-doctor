from typing import NewType
from uuid import UUID

# UUIDs at runtime; distinct names for type checkers (amendment-01 rev 2 §3.5).
OrganizationId = NewType("OrganizationId", UUID)
DeviceId = NewType("DeviceId", UUID)
ProfileId = NewType("ProfileId", UUID)
CaseId = NewType("CaseId", UUID)
EventId = NewType("EventId", UUID)
