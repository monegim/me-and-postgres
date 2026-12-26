set -eu

if [ ! -s "$PGDATA/PG_VERSION" ]; then
    install -d -o postgres -g postgres -m 700 "$PGDATA"
    gosu postgres pg_basebackup -h postgres -U replicator -D "$PGDATA" -R -X stream
fi

exec docker-entrypoint.sh postgres
