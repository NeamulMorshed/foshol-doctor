"""identity: enrolment codes, devices and hashed tokens, with forced row-level security

Revision ID: 0003
Revises: 0002

Two lookups happen before the organisation is known (redeeming an enrolment code,
resolving a token), so they are SECURITY DEFINER functions. Their owner must bypass RLS:
locally that is fasol_owner, the image superuser; staging and production provision a
BYPASSRLS owner role.
"""

from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA identity")
    op.execute(
        """
        CREATE TABLE identity.enrolment_codes (
            code_sha256     char(64) PRIMARY KEY,
            organization_id uuid NOT NULL,
            expires_at      timestamptz NOT NULL,
            max_uses        integer NOT NULL CHECK (max_uses >= 1),
            uses            integer NOT NULL DEFAULT 0,
            created_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute(
        """
        CREATE TABLE identity.devices (
            device_id       uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            public_key      bytea NOT NULL,
            enrolled_at     timestamptz NOT NULL DEFAULT now(),
            revoked_at      timestamptz
        )
        """
    )
    op.execute(
        """
        CREATE TABLE identity.tokens (
            token_sha256    char(64) PRIMARY KEY,
            kind            text NOT NULL CHECK (kind IN ('access', 'refresh')),
            device_id       uuid NOT NULL REFERENCES identity.devices (device_id),
            organization_id uuid NOT NULL,
            family_id       uuid NOT NULL,
            expires_at      timestamptz NOT NULL,
            used_at         timestamptz,
            revoked_at      timestamptz,
            created_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX tokens_family_idx ON identity.tokens (family_id)")
    for table in ("enrolment_codes", "devices", "tokens"):
        op.execute(f"ALTER TABLE identity.{table} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE identity.{table} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY org_isolation ON identity.{table} USING ({_ORG}) WITH CHECK ({_ORG})"
        )

    op.execute(
        """
        CREATE FUNCTION identity.redeem_enrolment_code(p_code_sha256 char(64)) RETURNS uuid
        LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, identity AS $$
            UPDATE identity.enrolment_codes SET uses = uses + 1
            WHERE code_sha256 = p_code_sha256 AND expires_at > now() AND uses < max_uses
            RETURNING organization_id
        $$
        """
    )
    op.execute(
        """
        CREATE FUNCTION identity.resolve_token(p_token_sha256 char(64), p_kind text)
        RETURNS TABLE (
            device_id uuid, organization_id uuid, family_id uuid, expires_at timestamptz,
            used boolean, revoked boolean, device_revoked boolean
        )
        LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, identity AS $$
            SELECT t.device_id, t.organization_id, t.family_id, t.expires_at,
                   t.used_at IS NOT NULL, t.revoked_at IS NOT NULL, d.revoked_at IS NOT NULL
            FROM identity.tokens t JOIN identity.devices d USING (device_id)
            WHERE t.token_sha256 = p_token_sha256 AND t.kind = p_kind
        $$
        """
    )
    for function in ("redeem_enrolment_code(char)", "resolve_token(char, text)"):
        op.execute(f"REVOKE ALL ON FUNCTION identity.{function} FROM PUBLIC")
        op.execute(f"GRANT EXECUTE ON FUNCTION identity.{function} TO fasol_app")

    op.execute("GRANT USAGE ON SCHEMA identity TO fasol_app")
    op.execute("GRANT INSERT ON identity.enrolment_codes TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON identity.devices TO fasol_app")
    op.execute("GRANT SELECT, INSERT, UPDATE (used_at, revoked_at) ON identity.tokens TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA identity CASCADE")
