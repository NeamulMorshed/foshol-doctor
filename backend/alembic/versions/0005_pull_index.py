"""cases.case_events: index for pull (profile, server_seq)

Revision ID: 0005
Revises: 0004
"""

from alembic import op

revision = "0005"
down_revision = "0004"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        "CREATE INDEX case_events_profile_seq_idx ON cases.case_events (profile_id, server_seq)"
    )


def downgrade() -> None:
    op.execute("DROP INDEX cases.case_events_profile_seq_idx")
