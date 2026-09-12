import base64
import hashlib
import json
from pathlib import Path

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

MANIFEST = "manifest.json"
SIGNATURE = "manifest.sig"


def sign_pack(built: Path, private_key_pem: bytes) -> dict:
    """Write manifest.json (every file, its sha256 and size) and manifest.sig, an Ed25519
    signature over the manifest's exact bytes (phase-1b decision P1b-4)."""
    # The key file has no passphrase: it lives in mewvault/secrets/ and the release environment.
    key = serialization.load_pem_private_key(private_key_pem, None)
    if not isinstance(key, Ed25519PrivateKey):
        raise ValueError("the pack-signing key must be Ed25519")
    pack = json.loads((built / "pack.json").read_text(encoding="utf-8"))
    files = [
        {
            "path": path.relative_to(built).as_posix(),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "size": path.stat().st_size,
        }
        for path in sorted(built.rglob("*"))
        if path.is_file() and path.name not in (MANIFEST, SIGNATURE)
    ]
    manifest = {
        "format": 1,
        "content_version": pack["content_version"],
        "pack_id": pack["id"],
        "version": pack["version"],
        "min_app_version": pack["min_app_version"],
        "files": files,
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    (built / MANIFEST).write_bytes(body)
    (built / SIGNATURE).write_text(base64.b64encode(key.sign(body)).decode() + "\n")
    return manifest


def new_key() -> tuple[bytes, str]:
    """A new pack-signing key: the PEM private key (for mewvault/secrets and the release
    environment) and the raw public key in base64 (backend setting, app --dart-define)."""
    key = Ed25519PrivateKey.generate()
    private_pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    return private_pem, base64.b64encode(public).decode()
