exercise "21" "A primary has no standby. Seed a physical copy and establish streaming." \
    'Use replica. Inspect pg_stat_replication and standby "SELECT pg_is_in_recovery()"' \
    'CREATE TABLE seed(id int); INSERT INTO seed VALUES(7)' \
    '!replica' \
    '!test "$(svalue '\''SELECT id FROM seed'\'')" = 7'

exercise "22" "A standby is offline. Restart it and prove it caught up." \
    'Inspect /tmp/standby.log and use replica_start' \
    '!replica; replica_stop; sql "CREATE TABLE missing(id int)"' \
    '!replica_start' \
    '!wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE replay_lsn>=pg_current_wal_lsn()"'

exercise "23" "The standby accepts reads but is stale. Resume WAL replay." \
    'Compare flush_lsn and replay_lsn. Inspect pg_get_wal_replay_pause_state() on the standby' \
    '!replica; standby "SELECT pg_wal_replay_pause()"; sql "CREATE TABLE delayed(id int)"' \
    '!standby "SELECT pg_wal_replay_resume()"' \
    '!wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE replay_lsn>=pg_current_wal_lsn()"'

exercise "24" "The standby points to a nonexistent port. Restore its upstream connection." \
    'Inspect /tmp/standby.log and primary_conninfo in /tmp/standby/postgresql.auto.conf' \
    '!replica; standby "ALTER SYSTEM SET primary_conninfo='\''host=/tmp port=5999 user=postgres'\''"; replica_stop; replica_start' \
    '!standby "ALTER SYSTEM SET primary_conninfo='\''host=/tmp port=5432 user=postgres'\''"; replica_stop; replica_start' \
    '!wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE state='\''streaming'\''"'

exercise "25" "A disconnected consumer is retaining WAL. Remove the abandoned physical slot." \
    'Inspect pg_replication_slots and pg_wal_lsn_diff' \
    'SELECT pg_create_physical_replication_slot('\''retired'\'',true); SELECT pg_switch_wal()' \
    'SELECT pg_drop_replication_slot('\''retired'\'')' \
    'SELECT NOT EXISTS(SELECT FROM pg_replication_slots WHERE slot_name='\''retired'\'')'

exercise "26" "An active standby lacks a retention slot. Attach it to the existing slot named durable." \
    'Set primary_slot_name on the standby and reload' \
    '!replica; sql "SELECT pg_create_physical_replication_slot('\''durable'\'')"' \
    '!standby "ALTER SYSTEM SET primary_slot_name='\''durable'\''"; standby "SELECT pg_reload_conf()"' \
    '!wait_for "SELECT active FROM pg_replication_slots WHERE slot_name='\''durable'\''"'

exercise "27" "A standby delays replay by a minute. Remove the delay." \
    'SHOW recovery_min_apply_delay on the standby' \
    '!replica; standby "ALTER SYSTEM SET recovery_min_apply_delay='\''1min'\''"; replica_stop; replica_start' \
    '!standby "ALTER SYSTEM RESET recovery_min_apply_delay"; replica_stop; replica_start' \
    '!test "$(svalue '\''SHOW recovery_min_apply_delay'\'')" = 0'

exercise "28" "A standby is streaming asynchronously. Require synchronous acknowledgement by one standby." \
    'Inspect pg_stat_replication.application_name and sync_state' \
    '!replica' \
    '!sql "ALTER SYSTEM SET synchronous_standby_names='\''*'\''"; sql "SELECT pg_reload_conf()"' \
    '!wait_for "SELECT count(*)=1 FROM pg_stat_replication WHERE sync_state='\''sync'\''"'

exercise "29" "An invalid synchronous standby name stalls writes. Restore asynchronous commits." \
    'Check synchronous_standby_names. ALTER SYSTEM and reload do not need a data commit.' \
    '!sql "ALTER SYSTEM SET synchronous_standby_names='\''missing'\''"; sql "SELECT pg_reload_conf()"; wait_for "SELECT current_setting('\''synchronous_standby_names'\'')='\''missing'\''"' \
    '!sql "ALTER SYSTEM RESET synchronous_standby_names"; sql "SELECT pg_reload_conf()"' \
    '!wait_for "SELECT current_setting('\''synchronous_standby_names'\'')='\'''\''"'

exercise "30" "Fail over after the old primary has been fenced. Promote the standby and verify writes." \
    'Confirm the original server is stopped. Use standby "SELECT pg_promote()"' \
    '!replica; stop' \
    '!standby "SELECT pg_promote()"' \
    '!test ! -f "$PGDATA/postmaster.pid"; test "$(svalue '\''SELECT NOT pg_is_in_recovery()'\'')" = t; standby "CREATE TEMP TABLE writable(id int)"'

exercise "31" "A logical consumer needs logical decoding. Configure WAL level and restart." \
    'Check SHOW wal_level and pg_settings.context' \
    'SELECT 1' \
    '!sql "ALTER SYSTEM SET wal_level=logical"; restart' \
    'SELECT current_setting('\''wal_level'\'')='\''logical'\'''

exercise "32" "A logical slot accumulates changes. Consume its backlog using test_decoding." \
    'Compare confirmed_flush_lsn and pg_current_wal_lsn()' \
    '!sql "ALTER SYSTEM SET wal_level=logical"; restart; sql "SELECT pg_create_logical_replication_slot('\''events'\'','\''test_decoding'\'')"; sql "CREATE TABLE events(id int); INSERT INTO events VALUES(1)"' \
    'SELECT * FROM pg_logical_slot_get_changes('\''events'\'',NULL,NULL)' \
    'SELECT confirmed_flush_lsn>=pg_current_wal_lsn() FROM pg_replication_slots WHERE slot_name='\''events'\'''

exercise "33" "An update publication has no replica identity. Use the existing unique index." \
    'Inspect pg_class.relreplident and pg_index.indisreplident' \
    'CREATE TABLE ledger(id int NOT NULL, amount int); CREATE UNIQUE INDEX ledger_key ON ledger(id); CREATE PUBLICATION pub FOR TABLE ledger' \
    'ALTER TABLE ledger REPLICA IDENTITY USING INDEX ledger_key' \
    'SELECT indisreplident FROM pg_index WHERE indexrelid='\''ledger_key'\''::regclass'

exercise "34" "A publication omits the audit table. Add it without dropping the existing table." \
    'Inspect pg_publication_tables' \
    'CREATE TABLE orders(id int PRIMARY KEY); CREATE TABLE audit(id int PRIMARY KEY); CREATE PUBLICATION pub FOR TABLE orders' \
    'ALTER PUBLICATION pub ADD TABLE audit' \
    'SELECT count(*)=2 FROM pg_publication_tables WHERE pubname='\''pub'\'''

exercise "35" "A publication exposes deletes. Limit it to inserts and updates." \
    'Inspect pg_publication flags' \
    'CREATE PUBLICATION feed' \
    'ALTER PUBLICATION feed SET (publish='\''insert, update'\'')' \
    'SELECT pubinsert AND pubupdate AND NOT pubdelete AND NOT pubtruncate FROM pg_publication WHERE pubname='\''feed'\'''

exercise "36" "A change feed exposes a private column. Publish only id and status." \
    'Check pg_publication_tables.attnames' \
    'CREATE TABLE account(id int PRIMARY KEY,status text,secret text); CREATE PUBLICATION feed FOR TABLE account' \
    'ALTER PUBLICATION feed SET TABLE account(id,status)' \
    'SELECT attnames=ARRAY['\''id'\'','\''status'\'']::name[] FROM pg_publication_tables WHERE pubname='\''feed'\'''

exercise "37" "A tenant feed exports all tenants. Restrict it to tenant 4." \
    'Check pg_publication_tables.rowfilter and replica identity' \
    'CREATE TABLE sales(tenant int,id int,PRIMARY KEY(tenant,id)); CREATE PUBLICATION feed FOR TABLE sales' \
    'ALTER PUBLICATION feed SET TABLE sales WHERE (tenant=4)' \
    'SELECT rowfilter='\''(tenant = 4)'\'' FROM pg_publication_tables WHERE pubname='\''feed'\'''

exercise "38" "A dedicated replication login cannot connect for streaming. Grant the missing attribute." \
    'Check pg_roles. Avoid superuser privileges.' \
    'CREATE ROLE sender LOGIN' \
    'ALTER ROLE sender REPLICATION' \
    'SELECT rolreplication AND rolcanlogin AND NOT rolsuper FROM pg_roles WHERE rolname='\''sender'\'''

exercise "39" "WAL senders are disabled. Restore capacity for four simultaneous senders." \
    'Inspect max_wal_senders and pending_restart' \
    '!sql "ALTER SYSTEM SET max_wal_senders=0"; restart' \
    '!sql "ALTER SYSTEM SET max_wal_senders=4"; restart' \
    'SELECT current_setting('\''max_wal_senders'\'')='\''4'\'''

exercise "40" "A retention policy permits unlimited WAL per slot. Set a 64 MB cap and reload." \
    'Inspect max_slot_wal_keep_size. A cap can invalidate a lagging slot.' \
    'SELECT 1' \
    '!sql "ALTER SYSTEM SET max_slot_wal_keep_size='\''64MB'\''"; sql "SELECT pg_reload_conf()"' \
    '!wait_for "SELECT current_setting('\''max_slot_wal_keep_size'\'')='\''64MB'\''"'
