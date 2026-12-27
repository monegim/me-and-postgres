#!/usr/bin/env bash
export PSQL_PAGER=cat
# Sourced in the disposable database container, including by the interactive shell.
export PGUSER=postgres PGDATABASE=postgres PGCONNECT_TIMEOUT=2
PS1="dbre-101> "
db() { psql -X -v ON_ERROR_STOP=1 -c "$1"; }
pools() { psql -X -h pool -d pgbouncer -c 'SHOW POOLS'; }
request() {
    timeout 2 psql -XAt -h pool -v ON_ERROR_STOP=1 -c \
        "SELECT payload FROM requests WHERE md5(id::text)=md5('42') FOR UPDATE"
}
sample() {
    local start end elapsed
    start=$(date +%s%3N)
    if [[ $(request) != ok ]]; then
        echo 'Client timed out or returned an unexpected result.' >&2
        return 1
    fi
    end=$(date +%s%3N)
    elapsed=$((end-start))
    echo "$elapsed"
}
measure() {
    local total=0 ms
    for i in 1 2 3 4 5; do
        ms=$(sample) || return 1
        total=$((total+ms))
    done
    echo "$((total/5))"
}
diagnose() {
    case "${1:-}" in
        lock|pool|plan) ;;
        *) echo "Use diagnose lock, diagnose pool or diagnose plan"; return 2 ;;
    esac
    echo "$1" > /tmp/diagnosis
    if [[ $1 == "$(cat /tmp/fault)" ]]; then
        echo 'Correct. Repair the fault, then run check.'
    else
        echo 'Diagnosis rejected. Compare the client, pool and database evidence.'
        return 1
    fi
}
check() {
    local ms baseline
    [[ -f /tmp/diagnosis ]] && cmp -s /tmp/diagnosis /tmp/fault || {
        echo 'Submit a correct diagnosis first.'; return 1
    }
    baseline=$(cat /tmp/baseline)
    ms=$(measure) || return 1
    echo "Mean client latency: ${ms}ms, baseline: ${baseline}ms"
    [[ $ms -le $((baseline*2+20)) ]] || { echo 'Still slow.'; return 1; }
    echo 'PASS 101'
}
solution() {
    [[ -f /tmp/diagnosis ]] || { echo 'Submit a diagnosis before viewing the solution.'; return 1; }
    case "$(cat /tmp/fault)" in
        pool|lock) echo "db \"SELECT pg_terminate_backend(pid,1000) FROM pg_stat_activity WHERE application_name='holder'\"" ;;
        plan) echo "db 'CREATE INDEX requests_key ON requests (md5(id::text))'" ;;
    esac
}
inject() {
    local choice=$1
    db "CREATE TABLE requests AS SELECT i AS id, 'ok'::text AS payload FROM generate_series(1,400000)i; CREATE INDEX requests_key ON requests (md5(id::text)); ANALYZE requests" >/dev/null
    measure > /tmp/baseline
    echo "$choice" > /tmp/fault
    case "$choice" in
        pool|lock)
            local target=() statement='SELECT 1'
            if [[ $choice == pool ]]; then target=(-h pool); else statement='UPDATE requests SET payload=payload WHERE id=42'; fi
            PGAPPNAME=holder psql -X "${target[@]}" -c "BEGIN; $statement; SELECT pg_sleep(600); ROLLBACK" >/tmp/holder.log 2>&1 &
            for i in {1..50}; do
                if [[ $(psql -XAtc "SELECT count(*) FROM pg_stat_activity WHERE application_name='holder' AND wait_event='PgSleep'") == 1 ]]; then break; fi
                sleep 0.1
            done
            [[ $i -lt 50 ]] || return 1
            ;;
        plan) db 'DROP INDEX requests_key' >/dev/null ;;
    esac
    echo "ALERT: checkout latency exceeds baseline ($(cat /tmp/baseline)ms)."
    if ms=$(sample); then
        echo "Latest request: ${ms}ms"
        [[ $ms -gt $(($(cat /tmp/baseline)*2+20)) ]] || return 1
    fi
}
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -eu
    if [[ $1 == test ]]; then
        inject "$2"
        if check >/dev/null; then exit 1; fi
        if [[ $2 == lock ]]; then wrong=pool; else wrong=lock; fi
        if diagnose "$wrong"; then exit 1; fi
        diagnose "$2"
        if check >/dev/null 2>&1; then exit 1; fi
        case "$2" in
            lock|pool) db "SELECT pg_terminate_backend(pid,1000) FROM pg_stat_activity WHERE application_name='holder'" ;;
            plan) db 'CREATE INDEX requests_key ON requests (md5(id::text))' ;;
        esac
        check
    else
        faults=(lock pool plan)
        inject "${faults[RANDOM%3]}"
        echo 'Use db "SQL", pools, request, sample, diagnose lock|pool|plan, solution, check, exit.'
        echo 'The workload repeats until you exit. Run a direct database query to inspect waits.'
        (while true; do request >/dev/null 2>&1 || true; sleep 0.2; done) &
        exec bash --rcfile /lab/slow.sh -i
    fi
fi
