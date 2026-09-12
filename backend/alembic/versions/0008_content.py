"""content: pack releases per organisation, and their content-addressed files

Revision ID: 0008
Revises: 0007
"""

from alembic import op

revision = "0008"
down_revision = "0007"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA content")
    op.execute(
        """
        CREATE TABLE content.releases (
            organization_id uuid NOT NULL,
            content_version text NOT NULL,
            pack_id         text NOT NULL,
            version         text NOT NULL,
            min_app_version text NOT NULL,
            manifest        text NOT NULL,
            signature       text NOT NULL,
            published_at    timestamptz NOT NULL DEFAULT now(),
            PRIMARY KEY (organization_id, content_version)
        )
        """
    )
    op.execute("ALTER TABLE content.releases ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE content.releases FORCE ROW LEVEL SECURITY")
    op.execute(
        f"CREATE POLICY org_isolation ON content.releases USING ({_ORG}) WITH CHECK ({_ORG})"
    )
    # Content-addressed and shared across organisations: a pack holds nothing personal.
    op.execute(
        """
        CREATE TABLE content.files (
            sha256     text PRIMARY KEY CHECK (sha256 ~ '^[0-9a-f]{64}$'),
            size_bytes integer NOT NULL CHECK (size_bytes >= 0),
            body       bytea NOT NULL
        )
        """
    )
    op.execute("GRANT USAGE ON SCHEMA content TO fasol_app")
    op.execute("GRANT SELECT ON content.releases, content.files TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA content CASCADE")
