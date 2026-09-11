from typing import Annotated
from uuid import uuid4

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings

KNOWN = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))


async def authenticate(token: str) -> DeviceContext | None:
    return KNOWN if token == "good-token" else None  # noqa: S105 -- not a password, a test fixture


def _client(env: str) -> TestClient:
    app = FastAPI()
    app.state.authenticate_device = authenticate

    @app.get("/who")
    def who(ctx: Annotated[DeviceContext, Depends(device_context)]) -> dict[str, str]:
        return {"device": str(ctx.device_id), "org": str(ctx.organization_id)}

    app.dependency_overrides[get_settings] = lambda: Settings(_env_file=None, env=env)
    return TestClient(app)


def test_a_valid_bearer_token_authenticates_in_any_environment():
    for env in ("local", "staging"):
        response = _client(env).get("/who", headers={"Authorization": "Bearer good-token"})
        assert response.json() == {
            "device": str(KNOWN.device_id),
            "org": str(KNOWN.organization_id),
        }


def test_a_bad_bearer_token_or_scheme_is_unauthorised():
    for header in ("Bearer bad-token", "Basic good-token", "Bearer"):
        response = _client("local").get("/who", headers={"Authorization": header})
        assert response.status_code == 401
        assert response.headers["www-authenticate"] == "Bearer"


def test_local_environment_accepts_dev_headers():
    device, org = uuid4(), uuid4()
    headers = {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}
    response = _client("local").get("/who", headers=headers)
    assert response.status_code == 200
    assert response.json() == {"device": str(device), "org": str(org)}


def test_missing_credentials_are_unauthorised():
    assert _client("local").get("/who").status_code == 401


def test_non_local_environment_refuses_dev_headers():
    headers = {"X-Dev-Device-Id": str(uuid4()), "X-Dev-Org-Id": str(uuid4())}
    assert _client("staging").get("/who", headers=headers).status_code == 401
