from collections.abc import AsyncIterator, Mapping, Sequence
from contextlib import asynccontextmanager

import sentry_sdk
from fastapi import FastAPI
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from fasol_api.cases.api.sync_router import router as sync_router
from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED, IngestEvents
from fasol_api.cases.application.pull_events import PullEvents
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.consent.application.record_consent_event import RecordConsentEvent
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.content.api.router import router as content_router
from fasol_api.content.repository import SqlContentRepository
from fasol_api.content.service import ContentService, load_public_key
from fasol_api.identity.api.device_router import router as device_router
from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolDevice
from fasol_api.identity.application.profile_memberships import ProfileMemberships
from fasol_api.identity.application.refresh_tokens import RefreshTokens
from fasol_api.identity.infrastructure.integrity import (
    LocalIntegrityVerifier,
    RejectingIntegrityVerifier,
)
from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.media.api.hooks_router import router as media_hooks_router
from fasol_api.media.repository import SqlMediaRepository
from fasol_api.media.service import MediaHooks
from fasol_api.shared.infrastructure.settings import Settings, get_settings
from fasol_api.shared.messaging.events import Subscriber


def build_subscribers(
    session_factory: async_sessionmaker[AsyncSession] | None,
) -> Mapping[str, Sequence[Subscriber]]:
    """Integration-event subscribers by topic (amendment-01 rev 2 §4.3).

    The worker runs them; each opens its own org_session through session_factory.
    """
    record_consent = RecordConsentEvent(
        uow_factory=lambda organization_id: SqlConsentUnitOfWork(session_factory, organization_id)
    )
    return {EVENT_ACCEPTED: [record_consent]}


def create_app(settings: Settings | None = None) -> FastAPI:
    # Composition root: the only place that knows which adapter backs which port.
    settings = settings or get_settings()
    # Fail closed: the tusd hook token must be overridden outside local, or the media
    # hooks endpoint is only protected by a value published in this repo (A7 fix wave).
    if (
        settings.env != "local" and settings.tusd_hook_token == "local-hook-token"  # noqa: S105 -- comparing to the fixed local-only sentinel, not a secret
    ):
        raise RuntimeError("FASOL_TUSD_HOOK_TOKEN must be set outside the local environment")
    if settings.sentry_dsn:
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)
    engine = create_async_engine(settings.database_url)
    session_factory = async_sessionmaker(engine, expire_on_commit=False)

    @asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[None]:
        yield
        await engine.dispose()

    app = FastAPI(title="Fasol Doctor API", version="0.1.0", lifespan=lifespan)
    app.state.session_factory = session_factory

    def identity_uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)

    # cases reaches identity only through its own ProfileAccess port (amendment-01 rev 2 §4.1).
    profiles = ProfileMemberships(uow_factory=identity_uow)
    app.state.ingest_events = IngestEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id),
        profiles=profiles,
    )
    app.state.pull_events = PullEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id),
        profiles=profiles,
    )

    signatures = EcdsaP256Signatures()
    token_lookup = SqlTokenLookup(session_factory)
    # Fail closed: only local accepts the fixed integrity token (A7, A13 configure Play).
    integrity = (
        LocalIntegrityVerifier() if settings.env == "local" else RejectingIntegrityVerifier()
    )
    app.state.enrol_device = EnrolDevice(
        codes=SqlEnrolmentRedemption(session_factory),
        uow_factory=identity_uow,
        integrity=integrity,
        signatures=signatures,
    )
    app.state.refresh_tokens = RefreshTokens(
        lookup=token_lookup, uow_factory=identity_uow, signatures=signatures
    )
    app.state.authenticate_device = AuthenticateDevice(lookup=token_lookup)
    app.state.media_hooks = MediaHooks(
        authenticate=app.state.authenticate_device,
        repository=SqlMediaRepository(session_factory),
    )
    app.state.content = ContentService(
        repository=SqlContentRepository(session_factory),
        public_key=load_public_key(settings.pack_signing_public_key),
    )

    app.include_router(sync_router)
    app.include_router(device_router)
    app.include_router(media_hooks_router)
    app.include_router(content_router)

    @app.get("/healthz")
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
