import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Literal

TokenKind = Literal["access", "refresh"]

ACCESS_TTL = timedelta(hours=1)
REFRESH_TTL = timedelta(days=90)

# Read aloud and typed from a QR fallback, so no 0/O, 1/I/L.
CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 10


def sha256_hex(secret: str) -> str:
    return hashlib.sha256(secret.encode()).hexdigest()


def new_token() -> str:
    return secrets.token_urlsafe(32)


def new_enrolment_code() -> str:
    return "".join(secrets.choice(CODE_ALPHABET) for _ in range(CODE_LENGTH))


def normalise_code(code: str) -> str:
    return code.strip().upper().replace("-", "").replace(" ", "")


def utcnow() -> datetime:
    return datetime.now(UTC)
