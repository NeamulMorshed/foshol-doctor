"""consent.ledger: every consent event per profile, kept by the consent subscriber

Revision ID: 0006
Revises: 0005
"""

from alembic import op

revision = "0006"
down_revision = "0005"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA consent")
    op.execute(
        """
        CREATE TABLE consent.ledger (
            event_id        uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            profile_id      uuid NOT NULL,
            kind            text NOT NULL CHECK (kind IN ('granted', 'withdrawn')),
            server_seq      bigint NOT NULL,
            recorded_at     timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX ledger_profile_idx ON consent.ledger (profile_id)")
    op.execute("ALTER TABLE consent.ledger ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE consent.ledger FORCE ROW LEVEL SECURITY")
    op.execute(f"CREATE POLICY org_isolation ON consent.ledger USING ({_ORG}) WITH CHECK ({_ORG})")
    op.execute("GRANT USAGE ON SCHEMA consent TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON consent.ledger TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA consent CASCADE")
