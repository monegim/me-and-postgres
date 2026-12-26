set -eu
export PGPASSWORD=postgres PGCONNECT_TIMEOUT=2
deadline=$((SECONDS + 90))
while (( SECONDS < deadline )); do
    time_utc=$(date -u +%FT%TZ)
    if address=$(psql -XAt -h 127.0.0.1 -p 5460 -U postgres -d postgres \
        -c "SELECT inet_server_addr() WHERE NOT pg_is_in_recovery() AND NOT current_setting('transaction_read_only')::boolean") && [[ -n $address ]]; then
        echo "$time_utc writable $address"
    else
        echo "$time_utc unavailable"
    fi
    sleep 1
done
