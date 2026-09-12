import base64
import hashlib
import json
import shutil
from pathlib import Path

import pytest
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
from jsonschema import Draft202012Validator

from fasol_content.build import build_pack
from fasol_content.cli import main
from fasol_content.sign import new_key, sign_pack

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"
SCHEMA = Path(__file__).resolve().parents[2] / "contracts/content/v1/pack-manifest.schema.json"


@pytest.fixture
def built(tmp_path: Path) -> Path:
    pack = tmp_path / "pack"
    shutil.copytree(FIXTURE, pack)
    return build_pack(pack, "dev", tmp_path / "built")


def public_key(b64: str) -> Ed25519PublicKey:
    return Ed25519PublicKey.from_public_bytes(base64.b64decode(b64))


def test_the_manifest_lists_every_file_and_the_signature_covers_its_bytes(built):
    private_pem, public_b64 = new_key()

    manifest = sign_pack(built, private_pem)

    Draft202012Validator(json.loads(SCHEMA.read_text())).validate(manifest)
    entry = next(f for f in manifest["files"] if f["path"] == "pack.json")
    assert entry == {
        "path": "pack.json",
        "sha256": hashlib.sha256((built / "pack.json").read_bytes()).hexdigest(),
        "size": (built / "pack.json").stat().st_size,
    }
    # The fixture pack's 9 gallery photos are real files too, copied under their sha256.
    assert len(manifest["files"]) == 10
    assert manifest["content_version"] == "fixture-rice@0.1.0"
    body = (built / "manifest.json").read_bytes()
    signature = base64.b64decode((built / "manifest.sig").read_text())
    public_key(public_b64).verify(signature, body)


def test_a_changed_manifest_no_longer_verifies(built):
    private_pem, public_b64 = new_key()
    sign_pack(built, private_pem)
    tampered = (built / "manifest.json").read_bytes().replace(b"0.1.0", b"0.1.1")
    signature = base64.b64decode((built / "manifest.sig").read_text())

    with pytest.raises(InvalidSignature):
        public_key(public_b64).verify(signature, tampered)


def test_signing_again_does_not_list_the_manifest_itself(built):
    private_pem, _ = new_key()
    sign_pack(built, private_pem)
    manifest = sign_pack(built, private_pem)
    assert "manifest.json" not in [f["path"] for f in manifest["files"]]
    assert "manifest.sig" not in [f["path"] for f in manifest["files"]]


def test_a_key_that_is_not_ed25519_is_refused(built):
    other = ec.generate_private_key(ec.SECP256R1()).private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    with pytest.raises(ValueError, match="Ed25519"):
        sign_pack(built, other)


def test_cli_keygen_then_sign(built, tmp_path, capsys):
    key_path = tmp_path / "pack-signing.pem"
    assert main(["keygen", "--private-out", str(key_path)]) == 0
    public_b64 = capsys.readouterr().out.strip()

    assert main(["sign", str(built), "--key", str(key_path)]) == 0

    signature = base64.b64decode((built / "manifest.sig").read_text())
    public_key(public_b64).verify(signature, (built / "manifest.json").read_bytes())
    assert oct(key_path.stat().st_mode)[-3:] == "600"
