from uuid import uuid4

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from fasol_api.media.api.hooks_router import get_media_hooks, router
from fasol_api.media.service import HookDecision
from fasol_api.shared.infrastructure.settings import Settings, get_settings


class FakeHooks:
    def __init__(self, decision: HookDecision) -> None:
        self.decision = decision
        self.pre_create_calls = []
        self.finished = []

    async def pre_create(self, *, authorization, metadata, size):
        self.pre_create_calls.append((authorization, dict(metadata), size))
        return self.decision

    async def post_finish(self, *, metadata, size, storage_key):
        self.finished.append((dict(metadata), size, storage_key))


def client(hooks) -> TestClient:
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_media_hooks] = lambda: hooks
    app.dependency_overrides[get_settings] = lambda: Settings(
        _env_file=None,
        tusd_hook_token="hook-secret",  # noqa: S106 -- not a secret, a test fixture
    )
    return TestClient(app)


def hook(kind: str, **upload) -> dict:
    return {
        "Type": kind,
        "Event": {
            "Upload": {"ID": "", "Size": 1024, "SizeIsDeferred": False, "MetaData": {}} | upload,
            "HTTPRequest": {"Method": "POST", "URI": "/v1/media/", "Header": {
                "Authorization": ["Bearer good-token"],
            }},
        },
    }  # fmt: skip


@pytest.fixture
def evidence() -> str:
    return str(uuid4())


def test_a_wrong_hook_token_is_forbidden(evidence):
    response = client(FakeHooks(HookDecision(reject=False))).post(
        "/v1/media/hooks", params={"token": "nope"}, json=hook("pre-create")
    )
    assert response.status_code == 403


def test_pre_create_forwards_the_bearer_and_answers_with_change_file_info(evidence):
    hooks = FakeHooks(
        HookDecision(reject=False, upload_id=evidence, metadata={"evidence_id": evidence})
    )

    response = client(hooks).post(
        "/v1/media/hooks",
        params={"token": "hook-secret"},
        json=hook("pre-create", MetaData={"evidence_id": evidence}),
    )

    assert response.json() == {
        "ChangeFileInfo": {"ID": evidence, "MetaData": {"evidence_id": evidence}}
    }
    assert hooks.pre_create_calls == [("Bearer good-token", {"evidence_id": evidence}, 1024)]


def test_a_rejection_becomes_reject_upload_with_its_status():
    hooks = FakeHooks(HookDecision(reject=True, status=401, body="invalid or expired access token"))

    response = client(hooks).post(
        "/v1/media/hooks", params={"token": "hook-secret"}, json=hook("pre-create")
    )

    assert response.json() == {
        "RejectUpload": True,
        "HTTPResponse": {"StatusCode": 401, "Body": "invalid or expired access token"},
    }


def test_post_finish_records_with_the_storage_key(evidence):
    hooks = FakeHooks(HookDecision(reject=False))

    response = client(hooks).post(
        "/v1/media/hooks",
        params={"token": "hook-secret"},
        json=hook(
            "post-finish",
            ID=f"{evidence}+multipart",
            MetaData={"evidence_id": evidence},
            Storage={"Type": "s3store", "Bucket": "fasol-media", "Key": evidence},
        ),
    )

    assert response.json() == {}
    assert hooks.finished == [({"evidence_id": evidence}, 1024, evidence)]
