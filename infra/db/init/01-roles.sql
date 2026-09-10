-- Runtime roles. Neither owns the tables, so FORCE ROW LEVEL SECURITY applies to both.
-- Idempotent: Postgres runs this on a fresh volume, and `make roles` re-applies it to an
-- existing one.
DO $$
BEGIN
    -- The API.
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'fasol_app') THEN
        CREATE ROLE fasol_app LOGIN PASSWORD 'fasol_app_local';
    END IF;
    -- The outbox dispatcher (amendment-01 rev 2 §4.3).
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'fasol_worker') THEN
        CREATE ROLE fasol_worker LOGIN PASSWORD 'fasol_worker_local';
    END IF;
END
$$;
