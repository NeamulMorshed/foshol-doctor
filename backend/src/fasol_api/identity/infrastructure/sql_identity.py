from collections.abc import Sequence
from dataclasses import asdict
from datetime import datetime
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.identity.application.ports import ResolvedToken
from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import TokenKind
from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId


class SqlEnrolmentRedemption:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def redeem(self, code_sha256: str) -> OrganizationId | None:
        async with self._factory() as session, session.begin():
            org = (
                await session.execute(
                    text("SELECT identity.redeem_enrolment_code(:code)"), {"code": code_sha256}
                )
            ).scalar_one()
        return None if org is None else OrganizationId(org)


class SqlTokenLookup:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def resolve(self, token_sha256: str, kind: TokenKind) -> ResolvedToken | None:
        async with self._factory() as session:
            row = (
                await session.execute(
                    text("SELECT * FROM identity.resolve_token(:token, :kind)"),
                    {"token": token_sha256, "kind": kind},
                )
            ).one_or_none()
        if row is None:
            return None
        return ResolvedToken(
            device_id=DeviceId(row.device_id),
            organization_id=OrganizationId(row.organization_id),
            family_id=row.family_id,
            expires_at=row.expires_at,
            used=row.used,
            revoked=row.revoked,
            device_revoked=row.device_revoked,
        )


class SqlDeviceRepository:
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def get(self, device_id: DeviceId) -> Device | None:
        row = (
            await self._session.execute(
                text(
                    "SELECT device_id, organization_id, public_key, "
                    "revoked_at IS NOT NULL AS revoked "
                    "FROM identity.devices WHERE device_id = :id"
                ),
                {"id": device_id},
            )
        ).one_or_none()
        if row is None:
            return None
        return Device(
            DeviceId(row.device_id), OrganizationId(row.organization_id), bytes(row.public_key),
            row.revoked,
        )  # fmt: skip

    async def add(self, device: Device) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.devices (device_id, organization_id, public_key) "
                "VALUES (:device_id, :organization_id, :public_key)"
            ),
            {
                "device_id": device.device_id,
                "organization_id": device.organization_id,
                "public_key": device.public_key_der,
            },
        )


class SqlTokenRepository:
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def add(self, tokens: Sequence[IssuedToken]) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.tokens "
                "(token_sha256, kind, device_id, organization_id, family_id, expires_at) "
                "VALUES (:token_sha256, :kind, :device_id, :organization_id, :family_id, "
                ":expires_at)"
            ),
            [asdict(t) for t in tokens],
        )

    async def mark_used(self, token_sha256: str) -> bool:
        row = (
            await self._session.execute(
                text(
                    "UPDATE identity.tokens SET used_at = now() "
                    "WHERE token_sha256 = :token AND used_at IS NULL RETURNING 1"
                ),
                {"token": token_sha256},
            )
        ).scalar_one_or_none()
        return row is not None

    async def revoke_family(self, family_id: UUID) -> None:
        await self._session.execute(
            text(
                "UPDATE identity.tokens SET revoked_at = now() "
                "WHERE family_id = :family AND revoked_at IS NULL"
            ),
            {"family": family_id},
        )


class SqlEnrolmentCodeRepository:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def add(self, code_sha256: str, expires_at: datetime, max_uses: int) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.enrolment_codes "
                "(code_sha256, organization_id, expires_at, max_uses) "
                "VALUES (:code, :org, :expires_at, :max_uses)"
            ),
            {
                "code": code_sha256,
                "org": self._organization_id,
                "expires_at": expires_at,
                "max_uses": max_uses,
            },
        )


class SqlProfileRepository:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def claim(self, profile_id: ProfileId, device_id: DeviceId) -> DeviceId | None:
        # The unique index sees every organisation's rows, RLS hides them from the SELECT:
        # a profile owned elsewhere is neither claimed nor returned.
        await self._session.execute(
            text(
                "INSERT INTO identity.device_profiles (profile_id, organization_id, device_id) "
                "VALUES (:profile, :org, :device) ON CONFLICT (profile_id) DO NOTHING"
            ),
            {"profile": profile_id, "org": self._organization_id, "device": device_id},
        )
        owner = (
            await self._session.execute(
                text("SELECT device_id FROM identity.device_profiles WHERE profile_id = :profile"),
                {"profile": profile_id},
            )
        ).scalar_one_or_none()
        return None if owner is None else DeviceId(owner)

    async def of_device(self, device_id: DeviceId) -> list[ProfileId]:
        rows = (
            await self._session.execute(
                text(
                    "SELECT profile_id FROM identity.device_profiles "
                    "WHERE device_id = :device ORDER BY claimed_at, profile_id"
                ),
                {"device": device_id},
            )
        ).scalars()
        return [ProfileId(row) for row in rows]
