"""media.objects: uploaded evidence, keyed by the evidence_added event id

Revision ID: 0007
Revises: 0006
"""

from alembic import op

revision = "0007"
down_revision = "0006"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA media")
    op.execute(
        """
        CREATE TABLE media.objects (
            evidence_id     uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            size_bytes      bigint NOT NULL CHECK (size_bytes >= 0),
            storage_key     text NOT NULL,
            uploaded_at     timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("ALTER TABLE media.objects ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE media.objects FORCE ROW LEVEL SECURITY")
    op.execute(f"CREATE POLICY org_isolation ON media.objects USING ({_ORG}) WITH CHECK ({_ORG})")
    op.execute("GRANT USAGE ON SCHEMA media TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON media.objects TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA media CASCADE")
