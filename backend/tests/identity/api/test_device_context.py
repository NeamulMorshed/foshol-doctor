from typing import Annotated
from uuid import uuid4

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def _client(env: str) -> TestClient:
    app = FastAPI()

    @app.get("/who")
    def who(ctx: Annotated[DeviceContext, Depends(device_context)]) -> dict[str, str]:
        return {"device": str(ctx.device_id), "org": str(ctx.organization_id)}

    app.dependency_overrides[get_settings] = lambda: Settings(_env_file=None, env=env)
    return TestClient(app)


def test_local_environment_accepts_dev_headers():
    device, org = uuid4(), uuid4()
    headers = {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}
    response = _client("local").get("/who", headers=headers)
    assert response.status_code == 200
    assert response.json() == {"device": str(device), "org": str(org)}


def test_missing_dev_headers_are_unauthorised():
    assert _client("local").get("/who").status_code == 401


def test_non_local_environment_refuses_dev_headers():
    headers = {"X-Dev-Device-Id": str(uuid4()), "X-Dev-Org-Id": str(uuid4())}
    assert _client("staging").get("/who", headers=headers).status_code == 401
