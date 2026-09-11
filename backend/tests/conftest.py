import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.shared.infrastructure.settings import Settings


@pytest.fixture
async def app_engine():
    engine = create_async_engine(Settings(_env_file=None).database_url)
    yield engine
    await engine.dispose()


@pytest.fixture
async def owner_engine():
    engine = create_async_engine(Settings(_env_file=None).migration_database_url)
    yield engine
    await engine.dispose()


@pytest.fixture
async def worker_engine():
    engine = create_async_engine(Settings(_env_file=None).worker_database_url)
    yield engine
    await engine.dispose()


@pytest.fixture
def session_factory(app_engine):
    return async_sessionmaker(app_engine, expire_on_commit=False)


@pytest.fixture
def worker_factory(worker_engine):
    return async_sessionmaker(worker_engine, expire_on_commit=False)
