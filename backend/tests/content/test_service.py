import base64
import hashlib
import json
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from fasol_api.content.repository import PublishOutcome, Release
from fasol_api.content.service import ContentService, PublishRejected, load_public_key
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

ORG = OrganizationId(uuid4())
DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=ORG)
PACK_JSON = b'{"format": 1}'


class FakeRepository:
    """Mimics SqlContentRepository's publish semantics: a byte-identical republish of the same
    content_version is a no-op, a different manifest under the same content_version is a
    conflict, and a conflict stores nothing (phase-1b review round 1, finding 2)."""

    def __init__(self, releases=()) -> None:
        self._releases = list(releases)
        self.files: dict[str, bytes] = {}
        self.stored: dict[str, Release] = {r.content_version: r for r in self._releases}

    async def releases(self, organization_id):
        return self._releases

    async def file(self, sha256):
        return self.files.get(sha256)

    async def publish(self, organization_id, release, files):
        existing = self.stored.get(release.content_version)
        if existing is not None:
            if (existing.manifest, existing.signature) == (release.manifest, release.signature):
                return PublishOutcome.DUPLICATE
            return PublishOutcome.CONFLICT
        self.files.update(files)
        self.stored[release.content_version] = release
        self._releases.append(release)
        return PublishOutcome.INSERTED


def release(version: str, min_app: str = "0.1.0") -> Release:
    return Release(
        content_version=f"fixture-rice@{version}",
        pack_id="fixture-rice",
        version=version,
        min_app_version=min_app,
        manifest="{}",
        signature="c2ln",
    )


def signed_manifest(overrides: dict | None = None, pack_json: bytes = PACK_JSON) -> dict:
    manifest = {
        "format": 1,
        "content_version": "fixture-rice@0.2.0",
        "pack_id": "fixture-rice",
        "version": "0.2.0",
        "min_app_version": "0.1.0",
        "files": [
            {
                "path": "pack.json",
                "sha256": hashlib.sha256(pack_json).hexdigest(),
                "size": len(pack_json),
            }
        ],
    }
    manifest.update(overrides or {})
    return manifest


def signed(
    key: Ed25519PrivateKey, pack_json: bytes = PACK_JSON, overrides: dict | None = None
) -> tuple[bytes, str]:
    manifest = signed_manifest(overrides, pack_json)
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    return body, base64.b64encode(key.sign(body)).decode()


def public_b64(key: Ed25519PrivateKey) -> str:
    raw = key.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    return base64.b64encode(raw).decode()


async def test_latest_is_the_newest_pack_this_app_can_read():
    service = ContentService(
        repository=FakeRepository(
            [release("0.2.0"), release("0.10.0"), release("0.11.0", min_app="9.0.0")]
        ),
        public_key=None,
    )

    latest = await service.latest(DEVICE, app_version="0.1.0")

    assert latest.version == "0.10.0"


async def test_no_compatible_pack_means_none():
    service = ContentService(
        repository=FakeRepository([release("0.2.0", min_app="1.0.0")]), public_key=None
    )
    assert await service.latest(DEVICE, app_version="0.1.0") is None


async def test_publish_checks_the_signature_and_every_file_then_stores_them():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)

    published, is_new = await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})

    assert is_new is True
    assert published.content_version == "fixture-rice@0.2.0"
    assert published.manifest == manifest.decode()
    assert repository.files == {hashlib.sha256(PACK_JSON).hexdigest(): PACK_JSON}


async def test_a_signature_from_another_key_is_rejected():
    repository = FakeRepository()
    service = ContentService(
        repository=repository,
        public_key=load_public_key(public_b64(Ed25519PrivateKey.generate())),
    )
    manifest, signature = signed(Ed25519PrivateKey.generate())

    with pytest.raises(PublishRejected, match="signature"):
        await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})
    assert repository.files == {} and repository.stored == {}


async def test_a_tampered_signature_is_rejected():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)
    raw = bytearray(base64.b64decode(signature))
    raw[0] ^= 0xFF
    tampered = base64.b64encode(bytes(raw)).decode()

    with pytest.raises(PublishRejected, match="signature"):
        await service.publish(ORG, manifest, tampered, {"pack.json": PACK_JSON})
    assert repository.files == {} and repository.stored == {}


async def test_a_file_that_does_not_match_its_hash_is_rejected():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)

    with pytest.raises(PublishRejected, match="pack.json"):
        await service.publish(ORG, manifest, signature, {"pack.json": b"something else"})
    assert repository.files == {} and repository.stored == {}


async def test_a_file_with_the_wrong_size_is_rejected():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    # sha256 matches the real bytes; size is signed as wrong anyway.
    manifest = signed_manifest()
    manifest["files"][0]["size"] = len(PACK_JSON) + 1
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    signature = base64.b64encode(key.sign(body)).decode()

    with pytest.raises(PublishRejected, match="pack.json"):
        await service.publish(ORG, body, signature, {"pack.json": PACK_JSON})
    assert repository.files == {} and repository.stored == {}


async def test_a_manifest_with_a_bad_version_string_is_rejected():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key, overrides={"version": "latest"})

    with pytest.raises(PublishRejected, match="version"):
        await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})
    assert repository.files == {} and repository.stored == {}


@pytest.mark.parametrize("path", ["../secret", "/etc/passwd"])
async def test_a_file_path_outside_the_pack_shape_is_rejected(path):
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(
        key, overrides={"files": [{"path": path, "sha256": "0" * 64, "size": 0}]}
    )

    with pytest.raises(PublishRejected, match="path"):
        await service.publish(ORG, manifest, signature, {path: b""})
    assert repository.files == {} and repository.stored == {}


async def test_publishing_needs_a_configured_public_key():
    manifest, signature = signed(Ed25519PrivateKey.generate())
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=None)

    with pytest.raises(PublishRejected, match="FASOL_PACK_SIGNING_PUBLIC_KEY"):
        await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})
    assert repository.files == {} and repository.stored == {}


async def test_republishing_the_same_manifest_is_a_no_op():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)
    await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})

    published, is_new = await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})

    assert is_new is False
    assert published.content_version == "fixture-rice@0.2.0"


async def test_republishing_a_different_manifest_for_the_same_version_is_rejected():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)
    await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})
    other_pack = b'{"format": 1, "changed": true}'
    changed_manifest, changed_signature = signed(key, pack_json=other_pack)

    with pytest.raises(PublishRejected, match="already published"):
        await service.publish(ORG, changed_manifest, changed_signature, {"pack.json": other_pack})
    # The first, good publish is untouched; the rejected attempt's file is not an orphan.
    assert repository.files == {hashlib.sha256(PACK_JSON).hexdigest(): PACK_JSON}
