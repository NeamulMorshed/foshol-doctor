import asyncio
import base64
import hashlib
import json
from pathlib import Path
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from fasol_api import content_cli
from fasol_api.content.repository import SqlContentRepository
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import get_settings

pytestmark = pytest.mark.integration


def _signed_pack(
    tmp_path: Path,
    key: Ed25519PrivateKey,
    *,
    write_pack_json: bool = True,
    extra_files: list[dict] | None = None,
) -> str:
    """Writes a built, signed pack under tmp_path and returns its content_version."""
    version = f"0.{uuid4().int % 10_000}.0"
    pack = json.dumps({"content_version": f"cli-test@{version}"}).encode()
    if write_pack_json:
        (tmp_path / "pack.json").write_bytes(pack)
    manifest = {
        "format": 1,
        "content_version": f"cli-test@{version}",
        "pack_id": "cli-test",
        "version": version,
        "min_app_version": "0.1.0",
        "files": [
            {"path": "pack.json", "sha256": hashlib.sha256(pack).hexdigest(), "size": len(pack)},
            *(extra_files or []),
        ],
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    (tmp_path / "manifest.json").write_bytes(body)
    (tmp_path / "manifest.sig").write_text(base64.b64encode(key.sign(body)).decode())
    return f"cli-test@{version}"


@pytest.fixture
def key(monkeypatch):
    key = Ed25519PrivateKey.generate()
    public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    monkeypatch.setenv("FASOL_PACK_SIGNING_PUBLIC_KEY", base64.b64encode(public).decode())
    get_settings.cache_clear()
    yield key
    get_settings.cache_clear()


def test_publishes_a_signed_built_pack(tmp_path, key, capsys):
    content_version = _signed_pack(tmp_path, key)

    content_cli.main([str(tmp_path), "--organization-id", str(uuid4())])

    assert capsys.readouterr().out.strip() == content_version


def test_publishes_a_pack_with_gallery_photos(tmp_path, key, capsys):
    photo = b"\xff\xd8 a photo"
    sha = hashlib.sha256(photo).hexdigest()
    (tmp_path / "images").mkdir()
    (tmp_path / "images" / f"{sha}.jpg").write_bytes(photo)
    content_version = _signed_pack(
        tmp_path,
        key,
        extra_files=[{"path": f"images/{sha}.jpg", "sha256": sha, "size": len(photo)}],
    )

    content_cli.main([str(tmp_path), "--organization-id", str(uuid4())])

    assert capsys.readouterr().out.strip() == content_version


def test_publishing_the_same_pack_twice_says_already_published(tmp_path, key, capsys):
    content_version = _signed_pack(tmp_path, key)
    org = str(uuid4())
    content_cli.main([str(tmp_path), "--organization-id", org])
    capsys.readouterr()

    content_cli.main([str(tmp_path), "--organization-id", org])

    assert capsys.readouterr().out.strip() == f"{content_version}: already published"


def _releases(session_factory, organization_id: OrganizationId) -> list:
    # A fresh asyncio.run per check: content_cli.main's own asyncio.run has already returned
    # (or raised) by the time this runs, so there is no nested-loop conflict.
    return asyncio.run(SqlContentRepository(session_factory).releases(organization_id))


def test_a_tampered_signature_is_rejected_before_anything_is_read_or_stored(
    tmp_path, key, capsys, session_factory
):
    _signed_pack(tmp_path, key)
    signature = (tmp_path / "manifest.sig").read_text()
    raw = bytearray(base64.b64decode(signature))
    raw[0] ^= 0xFF
    (tmp_path / "manifest.sig").write_text(base64.b64encode(bytes(raw)).decode())
    org = OrganizationId(uuid4())

    with pytest.raises(SystemExit) as excinfo:
        content_cli.main([str(tmp_path), "--organization-id", str(org)])

    assert excinfo.value.code == 1
    assert "rejected:" in capsys.readouterr().err
    assert _releases(session_factory, org) == []


def test_a_missing_listed_file_is_rejected_before_anything_is_stored(
    tmp_path, key, capsys, session_factory
):
    sha = uuid4().hex + uuid4().hex
    _signed_pack(
        tmp_path,
        key,
        extra_files=[{"path": f"audio/{sha}.opus", "sha256": sha, "size": 3}],
    )
    org = OrganizationId(uuid4())

    with pytest.raises(SystemExit) as excinfo:
        content_cli.main([str(tmp_path), "--organization-id", str(org)])

    assert excinfo.value.code == 1
    err = capsys.readouterr().err
    assert "rejected:" in err and "missing" in err
    assert _releases(session_factory, org) == []


@pytest.mark.parametrize("path", ["../secret", "/etc/passwd"])
def test_a_path_that_escapes_the_pack_directory_is_rejected(
    tmp_path, key, capsys, session_factory, path
):
    _signed_pack(tmp_path, key, extra_files=[{"path": path, "sha256": "0" * 64, "size": 0}])
    org = OrganizationId(uuid4())

    with pytest.raises(SystemExit) as excinfo:
        content_cli.main([str(tmp_path), "--organization-id", str(org)])

    assert excinfo.value.code == 1
    assert "rejected:" in capsys.readouterr().err
    assert _releases(session_factory, org) == []


def test_a_manifest_that_does_not_match_a_pack_json_on_disk_is_rejected(
    tmp_path, key, capsys, session_factory
):
    # pack.json is listed but never written: the manifest is well-formed and well-signed, but
    # the CLI must still refuse before storing anything (finding 1: verify, then trust).
    _signed_pack(tmp_path, key, write_pack_json=False)
    org = OrganizationId(uuid4())

    with pytest.raises(SystemExit) as excinfo:
        content_cli.main([str(tmp_path), "--organization-id", str(org)])

    assert excinfo.value.code == 1
    err = capsys.readouterr().err
    assert "rejected:" in err and "missing" in err
    assert _releases(session_factory, org) == []
