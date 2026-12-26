exercise "76" "Application connections fail while admin access still works. Free the slots held by the leaked pool." \
    'Inspect pg_stat_activity grouped by application_name. Target only leaked_pool sessions.' \
    '!sql "CREATE ROLE api LOGIN"; for i in {1..21}; do PGAPPNAME=leaked_pool PGOPTIONS="-c statement_timeout=0" psql -c "SELECT pg_sleep(300)" >/dev/null 2>&1 & done; wait_for "SELECT count(*)=21 FROM pg_stat_activity WHERE application_name='\''leaked_pool'\''"' \
    'SELECT pg_terminate_backend(pid,1000) FROM pg_stat_activity WHERE application_name='\''leaked_pool'\''' \
    '!PGUSER=api value "SELECT 1" | grep -qx 1'

exercise "77" "A long-running report is consuming a worker. Cancel its query without terminating other sessions." \
    'Inspect pg_stat_activity.query_start and application_name' \
    '!PGAPPNAME=report PGOPTIONS="-c statement_timeout=0" psql -c "SELECT pg_sleep(300)" >/dev/null 2>&1 & wait_for "SELECT count(*)=1 FROM pg_stat_activity WHERE application_name='\''report'\''"' \
    'SELECT pg_cancel_backend(pid) FROM pg_stat_activity WHERE application_name='\''report'\''' \
    '!wait_for "SELECT count(*)=0 FROM pg_stat_activity WHERE application_name='\''report'\''"'

exercise "78" "A session holds a table lock while idle in a transaction. Release it and verify an exclusive lock can be taken." \
    'Inspect pg_stat_activity.state and pg_locks. Canceling an idle query is ineffective.' \
    '!sql "CREATE TABLE stock(id int)"; { echo "BEGIN; LOCK TABLE stock IN SHARE MODE;"; sleep 300; } | PGAPPNAME=stuck psql >/dev/null 2>&1 & wait_for "SELECT count(*)=1 FROM pg_stat_activity WHERE application_name='\''stuck'\'' AND state='\''idle in transaction'\''"' \
    'SELECT pg_terminate_backend(pid,1000) FROM pg_stat_activity WHERE application_name='\''stuck'\''' \
    '!sql "BEGIN; LOCK TABLE stock IN ACCESS EXCLUSIVE MODE NOWAIT; ROLLBACK"'

exercise "79" "A prepared transaction is blocking a deployment. The coordinator confirms the transaction must roll back." \
    'Inspect pg_prepared_xacts and pg_locks' \
    '!sql "ALTER SYSTEM SET max_prepared_transactions=2"; restart; sql "CREATE TABLE queue(id int)"; sql "BEGIN; INSERT INTO queue VALUES(5); PREPARE TRANSACTION '\''abandoned'\''"' \
    'ROLLBACK PREPARED '\''abandoned'\''' \
    'SELECT NOT EXISTS(SELECT FROM pg_prepared_xacts) AND NOT EXISTS(SELECT FROM queue)'

exercise "80" "A database unexpectedly rejects writes in new sessions. Remove the database-level read-only override." \
    'Inspect default_transaction_read_only and pg_db_role_setting. Override transaction_read_only in the repair session first.' \
    'ALTER DATABASE postgres SET default_transaction_read_only=on' \
    'SET transaction_read_only=off; ALTER DATABASE postgres RESET default_transaction_read_only' \
    'SELECT NOT current_setting('\''transaction_read_only'\'')::boolean'

exercise "81" "A configuration change has not taken effect. Apply the pending shared_buffers setting." \
    'Check pg_settings.pending_restart. A reload is insufficient.' \
    '!sql "ALTER SYSTEM SET shared_buffers='\''48MB'\''"; sql "SELECT pg_reload_conf()"; wait_for "SELECT pending_restart FROM pg_settings WHERE name='\''shared_buffers'\''"' \
    '!restart' \
    'SELECT setting='\''6144'\'' AND NOT pending_restart FROM pg_settings WHERE name='\''shared_buffers'\'''

exercise "82" "A bad configuration entry prevents the next startup. Locate and remove it before restarting." \
    'Check pg_file_settings.error and /tmp/server.log' \
    '!echo "work_mem='\''1kB'\''" >> "$PGDATA/postgresql.conf"; sql "SELECT pg_reload_conf()"' \
    '!sed -i "/^work_mem=/d" "$PGDATA/postgresql.conf"; restart' \
    'SELECT NOT EXISTS(SELECT FROM pg_file_settings WHERE error IS NOT NULL)'

exercise "83" "A login is rejected after a credential rotation. Restore its database access without elevating privileges." \
    'Inspect rolvaliduntil and rolcanlogin. Use a new expiry policy.' \
    'CREATE ROLE batch LOGIN VALID UNTIL '\''2000-01-01'\''' \
    'ALTER ROLE batch VALID UNTIL '\''infinity'\''' \
    'SELECT rolvaliduntil>now() AND rolcanlogin AND NOT rolsuper FROM pg_roles WHERE rolname='\''batch'\'''

exercise "84" "A session accidentally disabled statement deadlines for every new connection to this database. Set a five-second limit." \
    'Inspect pg_db_role_setting. The lab uses PGOPTIONS, so check the database setting explicitly.' \
    'ALTER DATABASE postgres SET statement_timeout=0' \
    'ALTER DATABASE postgres SET statement_timeout='\''5s'\''' \
    '!test "$(PGOPTIONS= value '\''SHOW statement_timeout'\'')" = 5s'

exercise "85" "After a release, a table is inaccessible to the service role. Restore read access without changing ownership." \
    'Inspect pg_tables and role privileges. Test as service.' \
    'CREATE ROLE service; CREATE TABLE catalog AS SELECT 1 id; REVOKE ALL ON catalog FROM service' \
    'GRANT SELECT ON catalog TO service' \
    '!test "$(value '\''SET ROLE service; SELECT id FROM catalog'\'' | tail -1)" = 1'
