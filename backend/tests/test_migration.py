import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

pytestmark = pytest.mark.integration


async def test_row_level_security_is_enabled_and_forced(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'cases.case_events'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)


@pytest.mark.parametrize(
    "statement",
    [
        "UPDATE cases.case_events SET type = 'case_closed'",
        "DELETE FROM cases.case_events",
    ],
)
async def test_app_role_cannot_rewrite_history(app_engine, statement):
    async with app_engine.connect() as conn:
        with pytest.raises(DBAPIError, match="permission denied"):
            await conn.execute(text(statement))


async def test_schema_has_no_location_columns(owner_engine):
    async with owner_engine.connect() as conn:
        columns = (
            (
                await conn.execute(
                    text(
                        "SELECT column_name FROM information_schema.columns "
                        "WHERE table_schema = 'cases' AND table_name = 'case_events'"
                    )
                )
            )
            .scalars()
            .all()
        )
    forbidden = {"lat", "latitude", "lon", "lng", "longitude", "gps", "boundary", "tenure"}
    assert not forbidden & set(columns)


@pytest.mark.parametrize("table", ["enrolment_codes", "devices", "tokens", "device_profiles"])
async def test_identity_tables_force_row_level_security(owner_engine, table):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = to_regclass(:name)"
                ),
                {"name": f"identity.{table}"},
            )
        ).one()
    assert tuple(row) == (True, True)


async def test_the_consent_ledger_forces_row_level_security(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'consent.ledger'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)


async def test_media_objects_force_row_level_security(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'media.objects'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)
