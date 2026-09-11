"""identity.device_profiles: which device may write for which farmer profile

Revision ID: 0004
Revises: 0003

No foreign key to identity.devices: local dev-header devices (the Phase 0 exit test) are
never enrolled.
"""

from alembic import op

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute(
        """
        CREATE TABLE identity.device_profiles (
            profile_id      uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            claimed_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX device_profiles_device_idx ON identity.device_profiles (device_id)")
    op.execute("ALTER TABLE identity.device_profiles ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE identity.device_profiles FORCE ROW LEVEL SECURITY")
    op.execute(
        "CREATE POLICY org_isolation ON identity.device_profiles "
        f"USING ({_ORG}) WITH CHECK ({_ORG})"
    )
    op.execute("GRANT SELECT, INSERT ON identity.device_profiles TO fasol_app")


def downgrade() -> None:
    op.execute("DROP TABLE identity.device_profiles")
