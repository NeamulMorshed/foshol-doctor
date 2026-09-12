from dataclasses import replace
from uuid import uuid4

import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker

from fasol_api.content.repository import PublishOutcome, Release, SqlContentRepository
from fasol_api.shared.domain.ids import OrganizationId

pytestmark = pytest.mark.integration

RELEASE = Release(
    content_version="fixture-rice@0.2.0",
    pack_id="fixture-rice",
    version="0.2.0",
    min_app_version="0.1.0",
    manifest='{"format":1}\n',
    signature="c2ln",
)


@pytest.fixture
def owner_factory(owner_engine):
    # Publishing runs as the owner role; the API's role can only read (migration 0008).
    return async_sessionmaker(owner_engine, expire_on_commit=False)


async def test_a_published_release_is_read_back_by_its_organisation_only(
    owner_factory, session_factory
):
    org, other = OrganizationId(uuid4()), OrganizationId(uuid4())
    sha = uuid4().hex + uuid4().hex

    outcome = await SqlContentRepository(owner_factory).publish(org, RELEASE, {sha: b"pack"})
    assert outcome is PublishOutcome.INSERTED

    reader = SqlContentRepository(session_factory)
    assert await reader.releases(org) == [RELEASE]
    assert await reader.releases(other) == []
    assert await reader.file(sha) == b"pack"


async def test_publishing_the_same_version_twice_is_a_no_op(owner_factory):
    org = OrganizationId(uuid4())
    repository = SqlContentRepository(owner_factory)

    assert await repository.publish(org, RELEASE, {}) is PublishOutcome.INSERTED
    assert await repository.publish(org, RELEASE, {}) is PublishOutcome.DUPLICATE


async def test_a_different_manifest_for_the_same_version_is_a_conflict_and_stores_nothing(
    owner_factory, session_factory
):
    org = OrganizationId(uuid4())
    repository = SqlContentRepository(owner_factory)
    await repository.publish(org, RELEASE, {})
    changed = replace(RELEASE, manifest='{"format":1,"changed":true}\n')
    sha = uuid4().hex + uuid4().hex

    outcome = await repository.publish(org, changed, {sha: b"new-file"})

    assert outcome is PublishOutcome.CONFLICT
    assert await repository.file(sha) is None
    # The original release, and only it, is stored for this organisation — read back through
    # the app's own (RLS-restricted) role, not the owner role used to publish.
    assert await SqlContentRepository(session_factory).releases(org) == [RELEASE]


async def test_an_unknown_file_reads_as_none(session_factory):
    assert await SqlContentRepository(session_factory).file("0" * 64) is None
