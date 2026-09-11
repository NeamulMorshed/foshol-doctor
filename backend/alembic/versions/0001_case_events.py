"""case_events: append-only event log with forced row-level security

Revision ID: 0001
Revises:
"""

from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("CREATE SCHEMA cases")
    op.execute(
        """
        CREATE TABLE cases.case_events (
            event_id        uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            device_seq      bigint NOT NULL CHECK (device_seq >= 1),
            case_id         uuid NOT NULL,
            profile_id      uuid NOT NULL,
            type            text NOT NULL,
            schema_version  integer NOT NULL,
            device_time     timestamptz NOT NULL,
            content_version text NOT NULL,
            model_version   text,
            payload         jsonb NOT NULL,
            payload_sha256  char(64) NOT NULL,
            server_seq      bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
            received_at     timestamptz NOT NULL DEFAULT now(),
            UNIQUE (device_id, device_seq)
        )
        """
    )
    op.execute("CREATE INDEX case_events_case_id_idx ON cases.case_events (case_id)")
    op.execute("ALTER TABLE cases.case_events ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE cases.case_events FORCE ROW LEVEL SECURITY")
    # NULLIF: a pooled connection can carry an empty setting from an earlier transaction.
    op.execute(
        """
        CREATE POLICY org_isolation ON cases.case_events
        USING (organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid)
        WITH CHECK (
            organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid
        )
        """
    )
    op.execute("GRANT USAGE ON SCHEMA cases TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON cases.case_events TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA cases CASCADE")
