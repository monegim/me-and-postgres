exercise "86" "Create /tmp/health.sh that succeeds on a writable primary and fails on a standby." \
    'Use value with pg_is_in_recovery(). Test with PGPORT=5433.' \
    '!replica; echo "pg_isready" > /tmp/health.sh' \
    '!echo '\''test "$(value "SELECT NOT pg_is_in_recovery()")" = t'\'' > /tmp/health.sh' \
    '!bash /tmp/health.sh; ! PGPORT=5433 bash /tmp/health.sh'

exercise "87" "Build /tmp/slots.sh to report only inactive replication slot names, one per line." \
    'Use value with pg_replication_slots and ORDER BY' \
    'SELECT pg_create_physical_replication_slot('\''old'\''); SELECT pg_create_physical_replication_slot('\''unused'\'')' \
    '!echo "value \"SELECT slot_name FROM pg_replication_slots WHERE NOT active ORDER BY slot_name\"" > /tmp/slots.sh' \
    '!diff -u <(printf "old\nunused\n") <(bash /tmp/slots.sh)'

exercise "88" "Create /tmp/backup.sh that fails if the archive is invalid and succeeds on a good archive. Accept a path as argument." \
    'Use pg_restore --list with the path in $1' \
    '!pg_dump -Fc -f /tmp/backup; echo invalid > /tmp/work' \
    '!echo '\''pg_restore --list "$1" >/dev/null'\'' > /tmp/backup.sh' \
    '!bash /tmp/backup.sh /tmp/backup; ! bash /tmp/backup.sh /tmp/work 2>/dev/null'

exercise "89" "Write /tmp/preflight.sh that rejects pending restarts and accepts a clean server." \
    'Use pg_settings.pending_restart and a shell status test' \
    '!sql "ALTER SYSTEM SET shared_buffers='\''48MB'\''"; sql "SELECT pg_reload_conf()"; wait_for "SELECT pending_restart FROM pg_settings WHERE name='\''shared_buffers'\''"' \
    '!echo '\''test "$(value "SELECT NOT bool_or(pending_restart) FROM pg_settings")" = t'\'' > /tmp/preflight.sh' \
    '!test -s /tmp/preflight.sh; if value "SELECT bool_or(pending_restart) FROM pg_settings" | grep -qx t; then if bash /tmp/preflight.sh; then exit 1; fi; restart; fi; bash /tmp/preflight.sh'

exercise "90" "Build /tmp/size.sh to print the current database size in bytes as a single integer." \
    'Use pg_database_size and value. Compare against a live measurement.' \
    'CREATE TABLE payload AS SELECT i FROM generate_series(1,1000)i' \
    '!echo '\''value "SELECT pg_database_size(current_database())"'\'' > /tmp/size.sh' \
    '!test "$(bash /tmp/size.sh)" = "$(value '\''SELECT pg_database_size(current_database())'\'')"'
