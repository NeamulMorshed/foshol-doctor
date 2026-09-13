import re

from fasol_api import worker
from fasol_api.main import build_subscribers


def test_the_outbox_is_dispatched_every_five_seconds_and_at_startup():
    [job] = worker.WorkerSettings.cron_jobs
    assert job.coroutine is worker.dispatch_outbox
    assert job.second == set(range(0, 60, 5))
    assert job.run_at_startup is True


async def test_dispatch_outbox_hands_the_worker_factory_and_subscribers_on(monkeypatch):
    calls = []

    async def fake_dispatch(factory, subscribers, *, limit=None):
        calls.append((factory, subscribers, limit))
        return 3

    monkeypatch.setattr(worker, "dispatch_pending", fake_dispatch)
    ctx = {"worker_factory": object(), "subscribers": {}}

    assert await worker.dispatch_outbox(ctx) == 3
    assert calls == [(ctx["worker_factory"], {}, worker.BATCH)]


async def test_startup_builds_the_context_and_shutdown_disposes_it():
    ctx = {}
    await worker.startup(ctx)
    assert {"engines", "worker_factory", "subscribers"} <= ctx.keys()
    await worker.shutdown(ctx)


async def _started_with(monkeypatch, env: dict[str, str]) -> list[dict]:
    inits: list[dict] = []
    monkeypatch.setattr("sentry_sdk.init", lambda **kwargs: inits.append(kwargs))
    monkeypatch.delenv("FASOL_SENTRY_DSN", raising=False)
    for name, value in env.items():
        monkeypatch.setenv(name, value)
    worker.get_settings.cache_clear()
    ctx = {}
    try:
        await worker.startup(ctx)
    finally:
        await worker.shutdown(ctx)
        worker.get_settings.cache_clear()
    return inits


async def test_startup_sends_worker_errors_to_sentry_when_a_dsn_is_set(monkeypatch):
    inits = await _started_with(
        monkeypatch, {"FASOL_SENTRY_DSN": "https://key@example.invalid/1", "FASOL_ENV": "staging"}
    )

    assert inits == [{"dsn": "https://key@example.invalid/1", "environment": "staging"}]


async def test_startup_leaves_sentry_off_without_a_dsn(monkeypatch):
    assert await _started_with(monkeypatch, {}) == []


def test_every_subscribed_topic_is_module_dot_event():
    for topic in build_subscribers(None):
        assert re.fullmatch(r"[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*", topic)
