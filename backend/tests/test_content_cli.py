import base64
import hashlib
import json
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from fasol_api import content_cli
from fasol_api.shared.infrastructure.settings import get_settings

pytestmark = pytest.mark.integration


def test_publishes_a_signed_built_pack(tmp_path, monkeypatch, capsys):
    key = Ed25519PrivateKey.generate()
    public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    monkeypatch.setenv("FASOL_PACK_SIGNING_PUBLIC_KEY", base64.b64encode(public).decode())
    get_settings.cache_clear()
    version = f"0.{uuid4().int % 10_000}.0"
    pack = json.dumps({"content_version": f"cli-test@{version}"}).encode()
    (tmp_path / "pack.json").write_bytes(pack)
    manifest = {
        "format": 1,
        "content_version": f"cli-test@{version}",
        "pack_id": "cli-test",
        "version": version,
        "min_app_version": "0.1.0",
        "files": [
            {"path": "pack.json", "sha256": hashlib.sha256(pack).hexdigest(), "size": len(pack)}
        ],
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    (tmp_path / "manifest.json").write_bytes(body)
    (tmp_path / "manifest.sig").write_text(base64.b64encode(key.sign(body)).decode())

    content_cli.main([str(tmp_path), "--organization-id", str(uuid4())])

    assert capsys.readouterr().out.strip() == f"cli-test@{version}"
    get_settings.cache_clear()
