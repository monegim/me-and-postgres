#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
unset COMPOSE_FILE COMPOSE_PROJECT_NAME
db() {
    docker compose exec -T "$1" psql -X -v ON_ERROR_STOP=1 -U postgres -d app -Atc "$2"
}
case "$1" in
    up) docker compose up -d --wait ;;
    status)
        for node in source target; do
            echo "$node"
            db "$node" "SELECT current_setting('server_version'), pg_is_in_recovery(), to_regclass('orders')"
        done
        ;;
    migrate)
        [[ $(db source "SHOW server_version_num") == 16* ]]
        [[ $(db target "SHOW server_version_num") == 18* ]]
        [[ $(db target "SELECT to_regclass('orders') IS NULL") == t ]]
        # Recreate the one application login before restoring grants.
        if [[ $(db target "SELECT count(*) FROM pg_roles WHERE rolname='app_user'") == 0 ]]; then
            db target "CREATE ROLE app_user LOGIN PASSWORD 'lab-only'"
        fi
        docker compose exec -T -e PGPASSWORD=postgres target pg_dump -h source -U postgres -Fc app |
            docker compose exec -T target pg_restore -U postgres --single-transaction -d app
        db target "ANALYZE orders"
        ;;
    check)
        fingerprint="SELECT count(*), md5(string_agg(id || ':' || label, ',' ORDER BY id)) FROM orders"
        before=$(db source "$fingerprint")
        after=$(db target "$fingerprint")
        echo "Source $before"
        echo "Target $after"
        [[ "$before" == "$after" ]] || { echo "Data mismatch. Stop cutover." >&2; exit 1; }
        [[ $(db target "SELECT last_value >= (SELECT max(id) FROM orders) AND is_called FROM orders_id_seq") == t ]]
        docker compose exec -T -e PGPASSWORD=lab-only target psql -X -v ON_ERROR_STOP=1 -h target -U app_user -d app \
            -c "BEGIN; INSERT INTO orders(label) VALUES ('cutover-probe') RETURNING id; ROLLBACK;"
        echo "PASS: data, identity sequence and application write path"
        ;;
    clean) docker compose down --volumes ;;
    *) echo "Use up, status, migrate, check or clean." >&2; exit 2 ;;
esac
