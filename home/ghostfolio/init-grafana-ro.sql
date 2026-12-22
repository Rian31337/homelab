-- Read-only Postgres role for Grafana's Ghostfolio benchmark-comparison
-- dashboard (monitoring/grafana/provisioning/dashboards/
-- ghostfolio-benchmark-comparison.json), so Grafana never touches
-- Ghostfolio's data with anything but SELECT.
--
-- This only runs automatically via docker-entrypoint-initdb.d on a completely
-- FRESH postgres data directory (i.e. disaster recovery / first-ever setup).
-- For an already-existing volume (the normal case), this role must be
-- created once manually:
--
--   docker exec gf-postgres psql -U ghostfolio -d ghostfolio-db -f /path/to/this/file
--
-- The password below MUST match the one in
-- monitoring/grafana/provisioning/datasources/ghostfolio-postgres.yml.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'grafana_ro') THEN
    CREATE ROLE grafana_ro WITH LOGIN PASSWORD '__VAULT_grafana_ro_postgres_password__';
  END IF;
END
$$;

GRANT CONNECT ON DATABASE "ghostfolio-db" TO grafana_ro;
GRANT USAGE ON SCHEMA public TO grafana_ro;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO grafana_ro;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO grafana_ro;
