import json
from pathlib import Path
from uuid import uuid4

from fastapi import FastAPI
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.content.api.router import get_content, router
from fasol_api.content.repository import Release
from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
SCHEMA = json.loads((CONTRACTS / "content/v1/manifest-response.schema.json").read_text())
DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))
SHA = "ab" * 32
RELEASE = Release(
    content_version="fixture-rice@0.2.0",
    pack_id="fixture-rice",
    version="0.2.0",
    min_app_version="0.1.0",
    manifest='{"format":1}\n',
    signature="c2ln",
)


class FakeContent:
    def __init__(self, release: Release | None, files: dict[str, bytes]) -> None:
        self.release = release
        self.files = files
        self.asked: list[str] = []

    async def latest(self, device, app_version):
        self.asked.append(app_version)
        return self.release

    async def file(self, sha256):
        return self.files.get(sha256)


def client(content: FakeContent, *, authenticated: bool = True) -> TestClient:
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_content] = lambda: content
    if authenticated:
        app.dependency_overrides[device_context] = lambda: DEVICE
    return TestClient(app)


def test_manifest_answers_in_contract_shape_with_the_exact_signed_text():
    content = FakeContent(RELEASE, {})

    response = client(content).get("/v1/manifest", params={"app_version": "0.1.0"})

    assert response.status_code == 200
    Draft202012Validator(SCHEMA).validate(response.json())
    assert response.json()["manifest"] == RELEASE.manifest
    assert content.asked == ["0.1.0"]


def test_no_compatible_pack_is_204():
    response = client(FakeContent(None, {})).get("/v1/manifest", params={"app_version": "0.1.0"})
    assert response.status_code == 204


def test_app_version_must_be_semver():
    response = client(FakeContent(None, {})).get("/v1/manifest", params={"app_version": "latest"})
    assert response.status_code == 422


def test_a_file_is_served_by_its_hash_and_cached_forever():
    response = client(FakeContent(None, {SHA: b"pack"})).get(f"/v1/content/files/{SHA}")

    assert response.status_code == 200
    assert response.content == b"pack"
    assert "immutable" in response.headers["cache-control"]


def test_an_unknown_file_is_404_and_a_bad_hash_422():
    c = client(FakeContent(None, {}))
    assert c.get(f"/v1/content/files/{SHA}").status_code == 404
    assert c.get("/v1/content/files/not-a-hash").status_code == 422


def test_both_need_a_device():
    c = client(FakeContent(RELEASE, {SHA: b"pack"}), authenticated=False)
    assert c.get("/v1/manifest", params={"app_version": "0.1.0"}).status_code == 401
    assert c.get(f"/v1/content/files/{SHA}").status_code == 401
