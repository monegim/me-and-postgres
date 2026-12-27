export PSQL_PAGER=cat
set -eu -o pipefail
mode=$1
selected=$2
cd /tmp
export PGHOST=/tmp PGUSER=postgres PGDATABASE=postgres PGDATA=/tmp/primary
export PGOPTIONS='-c statement_timeout=15000'
unset PGPASSWORD
initdb -D template --no-locale -E UTF8 -A trust > /dev/null
cat >> template/postgresql.conf <<'CONF'
listen_addresses = ''
unix_socket_directories = '/tmp'
shared_buffers = '32MB'
max_connections = 24
log_min_messages = warning
CONF

sql() { psql -X -v ON_ERROR_STOP=1 -c "$1"; }
value() { psql -XAt -v ON_ERROR_STOP=1 -c "$1"; }
start() { pg_ctl -D "$PGDATA" -l /tmp/server.log -w start > /dev/null; }
stop() { pg_ctl -D "$PGDATA" -m fast -w stop > /dev/null; }
restart() { stop; start; }
standby() { PGPORT=5433 sql "$1"; }
svalue() { PGPORT=5433 value "$1"; }
replica_start() { pg_ctl -D /tmp/standby -l /tmp/standby.log -w start >/dev/null; }
replica_stop() { pg_ctl -D /tmp/standby -m fast -w stop >/dev/null; }
replica() {
    pg_basebackup -D /tmp/standby -R -X stream
    echo "port=5433" >> /tmp/standby/postgresql.conf
    replica_start
    wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE state='streaming'"
}
wait_for() {
    for i in {1..100}; do
        if [[ $(value "$1") == t ]]; then return 0; fi
        sleep 0.1
    done
    tail -10 /tmp/server.log >&2
    return 1
}
run_step() {
    if [[ $1 == !* ]]; then
        bash -e -o pipefail -c "${1:1}"
    else
        sql "$1"
    fi
}
check() {
    if [[ $proof == !* ]]; then
        run_step "$proof" || return 1
    else
        [[ $(value "$proof") == t ]] || return 1
    fi
    echo "PASS $number"
}
hint() { echo "$clue"; }
solution() { if [[ $fix == !* ]]; then echo "${fix#!}"; else printf "sql %q\n" "$fix"; fi; }
task() { echo "$number  $goal"; }
exercise() {
    [[ $selected == all || $selected == "$1" ]] || return 0
    export number=$1 goal=$2 clue=$3 fix=$5 proof=$6
    task
    cp -a template "$PGDATA"
    start
    run_step "$4" >/dev/null
    if [[ $mode == play ]]; then
        echo 'Commands: task, hint, sql "…", psql, check, solution, exit'
        echo 'Use solution to reveal the commands. Run them yourself, then check.'
        export PS1="dbre-$number> "
        exec bash --noprofile --norc -i
    fi
    if check >/dev/null 2>&1; then
        echo "Already passing before repair: $number" >&2
        exit 1
    fi
    run_step "$fix" >/dev/null
    check
    if [[ -f /tmp/standby/postmaster.pid ]]; then pg_ctl -D /tmp/standby -m fast -w stop >/dev/null; fi
    if [[ -f "$PGDATA/postmaster.pid" ]]; then stop; fi
    rm -rf "$PGDATA" /tmp/standby /tmp/backup /tmp/archive /tmp/work /tmp/marker /tmp/*.sh
}
export -f standby svalue replica_start replica_stop replica wait_for sql value start stop restart run_step check hint solution task
