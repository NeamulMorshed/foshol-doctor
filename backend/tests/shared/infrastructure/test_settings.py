from fasol_api.shared.infrastructure.settings import Settings


def test_defaults_target_the_local_environment(monkeypatch):
    monkeypatch.delenv("FASOL_ENV", raising=False)
    assert Settings(_env_file=None).env == "local"


def test_prefixed_environment_variables_override_defaults(monkeypatch):
    monkeypatch.setenv("FASOL_ENV", "staging")
    assert Settings(_env_file=None).env == "staging"
