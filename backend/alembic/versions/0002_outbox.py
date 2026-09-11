"""messaging.outbox: integration events that commit with the change that caused them

Revision ID: 0002
Revises: 0001

Needs the fasol_worker role (infra/db/init/01-roles.sql locally; `make migrate` applies it).
Staging and production roles are provisioned with the infrastructure, not by migrations.
"""

from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("CREATE SCHEMA messaging")
    op.execute(
        """
        CREATE TABLE messaging.outbox (
            id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
            organization_id uuid NOT NULL,
            topic           text NOT NULL,
            payload         jsonb NOT NULL,
            occurred_at     timestamptz NOT NULL DEFAULT now(),
            dispatched_at   timestamptz
        )
        """
    )
    op.execute(
        "CREATE INDEX outbox_pending_idx ON messaging.outbox (id) WHERE dispatched_at IS NULL"
    )
    op.execute("ALTER TABLE messaging.outbox ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE messaging.outbox FORCE ROW LEVEL SECURITY")
    # The app writes rows for its own organisation only and can't read the outbox back.
    op.execute(
        """
        CREATE POLICY app_writes_own_organisation ON messaging.outbox
        FOR INSERT TO fasol_app
        WITH CHECK (
            organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid
        )
        """
    )
    # The dispatcher delivers every organisation's rows; subscribers re-scope per row.
    op.execute(
        """
        CREATE POLICY worker_dispatches_every_organisation ON messaging.outbox
        TO fasol_worker USING (true) WITH CHECK (true)
        """
    )
    op.execute("GRANT USAGE ON SCHEMA messaging TO fasol_app, fasol_worker")
    op.execute("GRANT INSERT ON messaging.outbox TO fasol_app")
    op.execute("GRANT SELECT, UPDATE (dispatched_at) ON messaging.outbox TO fasol_worker")


def downgrade() -> None:
    op.execute("DROP SCHEMA messaging CASCADE")
