import pytest

from fasol_api.main import create_app
from fasol_api.shared.infrastructure.settings import Settings


def test_create_app_refuses_default_hook_token_outside_local():
    with pytest.raises(RuntimeError):
        create_app(Settings(_env_file=None, env="staging"))


def test_create_app_accepts_overridden_hook_token_outside_local():
    create_app(
        Settings(
            _env_file=None,
            env="staging",
            tusd_hook_token="something-real",  # noqa: S106 -- not a secret, a test fixture
        )
    )


def test_create_app_works_locally_with_default_hook_token():
    create_app(Settings(_env_file=None, env="local"))
