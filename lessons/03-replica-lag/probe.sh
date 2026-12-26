set -eu

# Connect through the same published ports as a host application.
client() {
    PGPASSWORD=postgres PGCONNECT_TIMEOUT=3 \
        psql -X -v ON_ERROR_STOP=1 -U postgres -h 127.0.0.1 -p "$1" -c "$2"
}

case "$1" in
    write)
        client 5432 "CREATE TABLE IF NOT EXISTS dbre_probe (id bigint GENERATED ALWAYS AS IDENTITY, written_at timestamptz DEFAULT clock_timestamp())"
        client 5432 "INSERT INTO dbre_probe DEFAULT VALUES RETURNING id, written_at"
        ;;
    read)
        for port in 5432 5433; do
            echo "Port $port"
            client "$port" "SELECT pg_is_in_recovery() AS standby, max(id) AS latest_probe FROM dbre_probe"
        done
        ;;
    *)
        echo "Use just probe write or just probe read" >&2
        exit 1
        ;;
esac
