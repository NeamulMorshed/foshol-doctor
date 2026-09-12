"""messaging.outbox: bounded retries, then a dead letter, so one bad message can't stall delivery

Revision ID: 0009
Revises: 0008
"""

from alembic import op

revision = "0009"
down_revision = "0008"
branch_labels = None
depends_on = None

_RETRY_COLUMNS = "attempts, last_error, next_attempt_at, dead_lettered_at"


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE messaging.outbox
            ADD COLUMN attempts         integer NOT NULL DEFAULT 0,
            ADD COLUMN last_error       text,
            ADD COLUMN next_attempt_at  timestamptz,
            ADD COLUMN dead_lettered_at timestamptz
        """
    )
    # A dead-lettered row is never delivered again, so it leaves the pending index.
    op.execute("DROP INDEX messaging.outbox_pending_idx")
    op.execute(
        "CREATE INDEX outbox_pending_idx ON messaging.outbox (id) "
        "WHERE dispatched_at IS NULL AND dead_lettered_at IS NULL"
    )
    op.execute(f"GRANT UPDATE ({_RETRY_COLUMNS}) ON messaging.outbox TO fasol_worker")


def downgrade() -> None:
    op.execute(f"REVOKE UPDATE ({_RETRY_COLUMNS}) ON messaging.outbox FROM fasol_worker")
    op.execute("DROP INDEX messaging.outbox_pending_idx")
    op.execute(
        "CREATE INDEX outbox_pending_idx ON messaging.outbox (id) WHERE dispatched_at IS NULL"
    )
    op.execute(
        "ALTER TABLE messaging.outbox DROP COLUMN attempts, DROP COLUMN last_error, "
        "DROP COLUMN next_attempt_at, DROP COLUMN dead_lettered_at"
    )
