# These drills share the isolated PostgreSQL shell from labs/environment.sh.
caught_up() {
    wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE state='streaming' AND replay_lsn>=pg_current_wal_lsn()"
}
setup_alert() {
    sql 'CREATE TABLE heartbeat(id int PRIMARY KEY); INSERT INTO heartbeat VALUES(1)'
    replica
    caught_up
    echo 'The idle standby is streaming. Build /tmp/alert.sh, then run check.'
}
alert_result() {
    local state
    state=$(bash /tmp/alert.sh) || return 1
    echo "Expected $1, got $state"
    [[ $state == "$1" ]]
}
test_alert() {
    test -s /tmp/alert.sh
    caught_up
    alert_result healthy
    standby 'SELECT pg_wal_replay_pause()' >/dev/null
    sql 'INSERT INTO heartbeat SELECT max(id)+1 FROM heartbeat' >/dev/null
    wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE flush_lsn>=pg_current_wal_lsn() AND replay_lsn<flush_lsn"
    local status=0
    alert_result stale || status=1
    standby 'SELECT pg_wal_replay_resume()' >/dev/null
    caught_up
    alert_result healthy || status=1
    # Keep the standby available for reads while its WAL receiver is disconnected.
    standby "ALTER SYSTEM SET primary_conninfo='host=/tmp port=5999 user=postgres'" >/dev/null
    replica_stop
    replica_start
    wait_for "SELECT count(*)=0 FROM pg_stat_replication"
    alert_result disconnected || status=1
    standby "ALTER SYSTEM SET primary_conninfo='host=/tmp port=5432 user=postgres'" >/dev/null
    replica_stop
    replica_start
    caught_up
    alert_result healthy || status=1
    return "$status"
}
setup_loss() {
    sql 'CREATE TABLE orders(id int PRIMARY KEY); INSERT INTO orders VALUES(1)'
    replica
    caught_up
    value "SELECT id, pg_current_wal_flush_lsn() FROM orders" > /tmp/receipts
    standby "ALTER SYSTEM SET primary_conninfo='host=/tmp port=5999 user=postgres'" >/dev/null
    replica_stop
    replica_start
    wait_for "SELECT count(*)=0 FROM pg_stat_replication"
    standby 'SELECT pg_wal_replay_pause()' >/dev/null
    sql 'INSERT INTO orders VALUES(2)' >/dev/null
    value "SELECT id, pg_current_wal_flush_lsn() FROM orders WHERE id=2" >> /tmp/receipts
    pg_ctl -D "$PGDATA" -m immediate -w stop >/dev/null
    echo 'The primary crashed. Client receipts (order ID | flush LSN after acknowledgment):'
    cat /tmp/receipts
}
loss_report() {
    [[ ! -f $PGDATA/postmaster.pid ]] || { echo 'Fence the old primary first.'; return 1; }
    [[ $(svalue 'SELECT pg_is_in_recovery()') == f ]] || { echo 'Promote first.'; return 1; }
    local missing
    missing=$(comm -23 <(cut -d'|' -f1 /tmp/receipts | sort) <(svalue 'SELECT id FROM orders' | sort))
    [[ $1 == "$missing" && $2 == hold ]] || { echo 'Reconcile the receipts and decide whether to hold writes.'; return 1; }
    printf '%s\n' "$missing" > /tmp/lost
    echo "Missing acknowledged order: $missing. Hold writes pending reconciliation."
}
setup_gap() {
    mkdir /tmp/archive
    printf "archive_mode=on\narchive_command='cp %%p /tmp/archive/%%f'\n" >> "$PGDATA/postgresql.conf"
    restart
    sql 'CREATE TABLE events(id int PRIMARY KEY); INSERT INTO events VALUES(1)'
    pg_basebackup -D /tmp/backup -X stream
    for point in before_gap missing_commit after_gap; do
        sql 'INSERT INTO events SELECT max(id)+1 FROM events'
        value "SELECT pg_create_restore_point('$point')" >/dev/null
        segment=$(value "SELECT pg_walfile_name(pg_switch_wal())")
        wait_for "SELECT last_archived_wal >= '$segment' FROM pg_stat_archiver"
        printf '%s %s\n' "$point" "$segment" >> /tmp/archive-index
    done
    rm "/tmp/archive/$(awk '$1=="missing_commit" {print $2}' /tmp/archive-index)"
    echo 'The archive has a gap. Compare /tmp/archive-index with /tmp/archive.'
}
restore_point() {
    [[ $1 =~ ^[a-z_]+$ ]] || return 1
    [[ ! -e /tmp/standby ]] || { echo 'Use a fresh session to retry.'; return 1; }
    cp -a /tmp/backup /tmp/standby
    printf "port=5433\narchive_mode=off\nrestore_command='cp /tmp/archive/%%f %%p'\nrecovery_target_name='%s'\nrecovery_target_action=promote\n" "$1" >> /tmp/standby/postgresql.conf
    touch /tmp/standby/recovery.signal
    replica_start
}
gap_report() {
    [[ ! -e /tmp/archive/$1 ]] && grep -qx "missing_commit $1" /tmp/archive-index || return 1
    [[ $2 == before_gap ]] || return 1
    printf '%s %s\n' "$1" "$2" > /tmp/gap-report
}
export -f caught_up setup_alert alert_result test_alert setup_loss loss_report setup_gap restore_point gap_report

exercise "102" "Write /tmp/alert.sh to classify healthy, stale and disconnected standby reads. Run check to inject all three states." \
    'Compare primary and standby heartbeat IDs using value and svalue. Check pg_stat_wal_receiver first. Quiet time is not a freshness failure.' \
    '!setup_alert' \
    '!cat > /tmp/alert.sh <<'\''SCRIPT'\''
set -eu
if [[ $(svalue "SELECT count(*) FROM pg_stat_wal_receiver WHERE status='\''streaming'\''") != 1 ]]; then
    echo disconnected
elif [[ $(svalue '\''SELECT max(id) FROM heartbeat'\'') != "$(value '\''SELECT max(id) FROM heartbeat'\'')" ]]; then
    echo stale
else
    echo healthy
fi
SCRIPT' \
    '!test_alert'

exercise "103" "Promote the isolated standby after a primary crash. Compare client receipts with recovered orders and submit loss_report ID hold." \
    'Replay was paused and the receiver disconnected before the last commit. Resume replay, promote, then inspect the standby.' \
    '!setup_loss' \
    '!standby "SELECT pg_wal_replay_resume()"; standby "SELECT pg_promote()"; standby "TABLE orders"; loss_report 2 hold' \
    '!test -s /tmp/lost; test ! -f "$PGDATA/postmaster.pid"; test "$(svalue '\''SELECT NOT pg_is_in_recovery() AND count(*)=1 AND max(id)=1 FROM orders'\'')" = t'

exercise "104" "Find the missing WAL segment. Restore the last reachable named point with restore_point NAME and submit gap_report SEGMENT NAME." \
    'The archive index is in chronological order. A later segment cannot bridge a gap. Inspect /tmp/standby.log and verify the restored rows.' \
    '!setup_gap' \
    '!gap_report "$(awk '\''$1=="missing_commit" {print $2}'\'' /tmp/archive-index)" before_gap; restore_point before_gap; standby "TABLE events"' \
    '!test -s /tmp/gap-report; test "$(svalue '\''SELECT NOT pg_is_in_recovery() AND array_agg(id ORDER BY id)=ARRAY[1,2] FROM events'\'')" = t'
