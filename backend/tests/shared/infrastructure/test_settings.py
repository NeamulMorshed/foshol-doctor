from fasol_api.shared.infrastructure.settings import Settings


def test_defaults_target_the_local_environment(monkeypatch):
    monkeypatch.delenv("FASOL_ENV", raising=False)
    assert Settings(_env_file=None).env == "local"


def test_prefixed_environment_variables_override_defaults(monkeypatch):
    monkeypatch.setenv("FASOL_ENV", "staging")
    assert Settings(_env_file=None).env == "staging"


def test_the_outbox_dispatcher_connects_as_the_worker_role(monkeypatch):
    monkeypatch.delenv("FASOL_WORKER_DATABASE_URL", raising=False)
    assert "//fasol_worker:" in Settings(_env_file=None).worker_database_url
