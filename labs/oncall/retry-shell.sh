export PSQL_PAGER=cat
export PGHOST=proxy PGUSER=postgres PGPASSWORD=postgres PGCONNECT_TIMEOUT=3
PS1="dbre-105> "
task() {
    echo 'Retry checkout-42 for 750 cents without charging twice.'
    echo 'Write /tmp/retry.sql using %(key)s and %(amount)s. Return one payment ID.'
    echo 'Use psql, hint, solution, check or exit. The check runs your SQL twice.'
}
hint() { echo 'Inspect payments and its unique key. Use INSERT ... ON CONFLICT ... RETURNING id.'; }
solution() {
    cat <<'SQL'
INSERT INTO payments(request_key,cents) VALUES (%(key)s,%(amount)s)
ON CONFLICT (request_key) DO UPDATE SET request_key=EXCLUDED.request_key
WHERE payments.cents=EXCLUDED.cents
RETURNING id;
SQL
}
check() { python /tmp/client.py check; }
if [[ ${1:-} == test ]]; then
    set -e
    if check; then exit 1; fi
    solution > /tmp/retry.sql
    check
else
    task
fi
