from datetime import UTC, datetime, timedelta

import pytest

from fasol_api.identity.application.enrol_device import EnrolDevice
from fasol_api.identity.application.ports import ResolvedToken
from fasol_api.identity.domain.tokens import normalise_code, sha256_hex


class Clock:
    def __init__(self) -> None:
        self.now = datetime(2026, 9, 28, 8, tzinfo=UTC)

    def __call__(self) -> datetime:
        return self.now

    def advance(self, delta: timedelta) -> None:
        self.now += delta


class FakeCodes:
    """EnrolmentRedemption: code hash -> [organisation, uses left]."""

    def __init__(self) -> None:
        self.codes = {}

    def add(self, code, organization_id, uses=1):
        self.codes[sha256_hex(normalise_code(code))] = [organization_id, uses]

    async def redeem(self, code_sha256):
        entry = self.codes.get(code_sha256)
        if entry is None or entry[1] < 1:
            return None
        entry[1] -= 1
        return entry[0]


class InMemoryIdentity:
    """The identity tables, the TokenLookup and the unit-of-work factory in one."""

    def __init__(self) -> None:
        self.devices = {}
        self.tokens = {}
        self.codes_added = []
        self.profiles = {}

    def __call__(self, organization_id):
        return _UnitOfWork(self, organization_id)

    async def resolve(self, token_sha256, kind):
        row = self.tokens.get(token_sha256)
        if row is None or row["token"].kind != kind:
            return None
        token = row["token"]
        return ResolvedToken(
            device_id=token.device_id,
            organization_id=token.organization_id,
            family_id=token.family_id,
            expires_at=token.expires_at,
            used=row["used"],
            revoked=row["revoked"],
            device_revoked=self.devices[token.device_id].revoked,
        )


class _Devices:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def get(self, device_id):
        device = self._world.devices.get(device_id)
        return device if device is not None and device.organization_id == self._org else None

    async def add(self, device):
        self._world.devices[device.device_id] = device


class _Tokens:
    def __init__(self, world) -> None:
        self._world = world

    async def add(self, tokens):
        for token in tokens:
            self._world.tokens[token.token_sha256] = {
                "token": token,
                "used": False,
                "revoked": False,
            }

    async def mark_used(self, token_sha256):
        row = self._world.tokens[token_sha256]
        if row["used"]:
            return False
        row["used"] = True
        return True

    async def revoke_family(self, family_id):
        for row in self._world.tokens.values():
            if row["token"].family_id == family_id:
                row["revoked"] = True


class _Codes:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def add(self, code_sha256, expires_at, max_uses):
        self._world.codes_added.append((self._org, code_sha256, expires_at, max_uses))


class _Profiles:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def claim(self, profile_id, device_id):
        org, owner = self._world.profiles.setdefault(profile_id, (self._org, device_id))
        return owner if org == self._org else None

    async def of_device(self, device_id):
        return [
            profile
            for profile, (org, owner) in self._world.profiles.items()
            if org == self._org and owner == device_id
        ]


class _UnitOfWork:
    def __init__(self, world, organization_id) -> None:
        self.devices = _Devices(world, organization_id)
        self.tokens = _Tokens(world)
        self.enrolment_codes = _Codes(world, organization_id)
        self.profiles = _Profiles(world, organization_id)

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return None


class FakeIntegrity:
    def __init__(self, ok: bool = True) -> None:
        self.ok = ok

    async def verify(self, integrity_token, device_id):
        return self.ok


class FakeSignatures:
    """A 'P-256 key' starts with P256:, and a valid signature is b'signed:' + message."""

    def is_p256_public_key(self, der):
        return der.startswith(b"P256:")

    def verify(self, public_key_der, message, signature_der):
        return public_key_der.startswith(b"P256:") and signature_der == b"signed:" + message


@pytest.fixture
def clock() -> Clock:
    return Clock()


@pytest.fixture
def world() -> InMemoryIdentity:
    return InMemoryIdentity()


@pytest.fixture
def codes() -> FakeCodes:
    return FakeCodes()


@pytest.fixture
def signatures() -> FakeSignatures:
    return FakeSignatures()


@pytest.fixture
def sign():
    return lambda message: b"signed:" + message.encode()


# Test modules can't import each other under --import-mode=importlib, so helpers are fixtures.
@pytest.fixture
def make_enrol(world, codes, clock, signatures):
    def make(integrity_ok: bool = True) -> EnrolDevice:
        return EnrolDevice(
            codes=codes,
            uow_factory=world,
            integrity=FakeIntegrity(ok=integrity_ok),
            signatures=signatures,
            clock=clock,
        )

    return make
