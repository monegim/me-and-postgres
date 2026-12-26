set -eu

psql -U postgres -v ON_ERROR_STOP=1 <<'SQL'
SELECT 'CREATE ROLE replicator LOGIN REPLICATION'
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'replicator')
\gexec
ALTER ROLE replicator PASSWORD 'replicator';
SQL

rule='host replication replicator all scram-sha-256'
if ! grep -Fxq "$rule" "$PGDATA/pg_hba.conf"; then
    printf '\n%s\n' "$rule" >> "$PGDATA/pg_hba.conf"
    psql -U postgres -c 'SELECT pg_reload_conf()'
fi
