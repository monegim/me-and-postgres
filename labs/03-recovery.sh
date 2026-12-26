exercise "41" "Take a physical backup and verify its manifest." \
    'Use pg_basebackup -D /tmp/backup and pg_verifybackup' \
    'CREATE TABLE orders(id int)' \
    '!pg_basebackup -D /tmp/backup -X stream' \
    '!pg_verifybackup /tmp/backup'

exercise "42" "A backup fails checksum verification. Identify the damaged copy and take a fresh backup." \
    'Run pg_verifybackup /tmp/backup; use a different destination for the new copy' \
    '!pg_basebackup -D /tmp/backup; echo damage >> /tmp/backup/PG_VERSION' \
    '!pg_basebackup -D /tmp/work' \
    '!pg_verifybackup /tmp/work'

exercise "43" "Bring a physical backup online on port 5433 and verify a recovery marker." \
    'Use /tmp/standby as the copied cluster and replica_start after setting port=5433' \
    '!sql "CREATE TABLE marker AS SELECT 44 id"; pg_basebackup -D /tmp/standby' \
    '!echo port=5433 >> /tmp/standby/postgresql.conf; replica_start' \
    '!test "$(svalue '\''SELECT id FROM marker'\'')" = 44'

exercise "44" "A backup missed cluster roles. Capture global objects in /tmp/work." \
    'Use pg_dumpall with the globals-only flag' \
    'CREATE ROLE app LOGIN' \
    '!pg_dumpall --globals-only > /tmp/work' \
    '!grep -q "CREATE ROLE app;" /tmp/work'

exercise "45" "Restore one missing table from a custom archive into the existing database." \
    'Inspect pg_restore --list /tmp/backup; select only lost' \
    '!sql "CREATE TABLE lost AS SELECT 42 id; CREATE TABLE kept(id int)"; pg_dump -Fc -f /tmp/backup; sql "DROP TABLE lost"' \
    '!pg_restore -t lost -d postgres /tmp/backup' \
    'SELECT id=42 FROM lost'

exercise "46" "Recover the original schema in an empty database without copying any data." \
    'Use pg_restore --schema-only in the database scratch' \
    '!sql "CREATE TABLE inventory AS SELECT 1 id"; pg_dump -Fc -f /tmp/backup; createdb scratch' \
    '!pg_restore --schema-only -d scratch /tmp/backup' \
    '!test "$(PGDATABASE=scratch value '\''SELECT count(*) FROM inventory'\'')" = 0'

exercise "47" "A restore into a pre-created table needs only data. Recover all ten rows." \
    'Try pg_restore --data-only' \
    '!sql "CREATE TABLE stock AS SELECT i id FROM generate_series(1,10)i"; pg_dump -Fc -f /tmp/backup; sql "TRUNCATE stock"' \
    '!pg_restore --data-only -d postgres /tmp/backup' \
    'SELECT count(*)=10 FROM stock'

exercise "48" "A restore failed because an owner is missing. Restore the table under the current login." \
    'Inspect the archive and use --no-owner' \
    '!sql "CREATE ROLE old_owner; CREATE TABLE report(id int); ALTER TABLE report OWNER TO old_owner"; pg_dump -Fc -f /tmp/backup; sql "DROP TABLE report; DROP ROLE old_owner"' \
    '!pg_restore --no-owner -d postgres /tmp/backup' \
    'SELECT tableowner='\''postgres'\'' FROM pg_tables WHERE tablename='\''report'\'''

exercise "49" "The archive destination is missing. Repair it and confirm a WAL segment arrives." \
    'Check pg_stat_archiver and /tmp/server.log' \
    '!printf "archive_mode=on\narchive_command='\''cp %%p /tmp/archive/%%f'\''\n" >> "$PGDATA/postgresql.conf"; restart; sql "SELECT pg_switch_wal()"' \
    '!mkdir /tmp/archive; sql "SELECT pg_reload_conf(); SELECT pg_switch_wal()"' \
    '!wait_for "SELECT archived_count>0 FROM pg_stat_archiver"'

exercise "50" "A backup policy requires a named recovery point before a deployment. Create pre_release and record its LSN in /tmp/work." \
    'Use pg_create_restore_point and value' \
    '!value "SELECT pg_current_wal_insert_lsn()" > /tmp/marker' \
    '!value "SELECT pg_create_restore_point('\''pre_release'\'')" > /tmp/work; sql "CHECKPOINT"' \
    '!test -s /tmp/work; pg_waldump -p "$PGDATA/pg_wal" -s "$(cat /tmp/marker)" -n 1 | grep pre_release >/dev/null'

exercise "51" "Recover to a named point before an accidental delete. Start the restored copy on port 5433." \
    'Inspect /tmp/archive and /tmp/standby. Set restore_command, recovery_target_name=before_delete, recovery_target_action=promote and create recovery.signal.' \
    '!mkdir /tmp/archive; printf "archive_mode=on\narchive_command='\''cp %%p /tmp/archive/%%f'\''\n" >> "$PGDATA/postgresql.conf"; restart; sql "CREATE TABLE orders AS SELECT 1 id"; pg_basebackup -D /tmp/standby -X stream; sql "INSERT INTO orders VALUES(2)"; sql "SELECT pg_create_restore_point('\''before_delete'\'')"; sql "DELETE FROM orders"; segment=$(value "SELECT pg_walfile_name(pg_switch_wal())"); wait_for "SELECT last_archived_wal>='\''$segment'\'' FROM pg_stat_archiver"' \
    '!printf "port=5433\narchive_mode=off\nrestore_command='\''cp /tmp/archive/%%f %%p'\''\nrecovery_target_name='\''before_delete'\''\nrecovery_target_action=promote\n" >> /tmp/standby/postgresql.conf; touch /tmp/standby/recovery.signal; replica_start' \
    '!test "$(svalue '\''SELECT count(*) FROM orders'\'')" = 2; test "$(svalue '\''SELECT pg_is_in_recovery()'\'')" = f'

exercise "52" "A logical archive excludes a critical table. Create a complete replacement in /tmp/work." \
    'Compare pg_restore --list /tmp/backup with the source schema' \
    '!sql "CREATE TABLE bills(id int); CREATE TABLE receipts(id int)"; pg_dump -Fc -T receipts -f /tmp/backup' \
    '!pg_dump -Fc -f /tmp/work' \
    '!pg_restore --list /tmp/work | grep -q "TABLE DATA public receipts"'

exercise "53" "A backup job uses plain SQL but the restore process needs a compressed archive. Produce a custom archive in /tmp/work." \
    'Check the header of /tmp/backup and use pg_dump -Fc' \
    '!sql "CREATE TABLE shipment(id int)"; pg_dump -f /tmp/backup' \
    '!pg_dump -Fc -f /tmp/work' \
    '!pg_restore --list /tmp/work | grep -q "TABLE public shipment"'

exercise "54" "Create a directory-format backup with two parallel workers under /tmp/work." \
    'Use pg_dump -Fd -j 2' \
    'CREATE TABLE a(id int); CREATE TABLE b(id int)' \
    '!pg_dump -Fd -j 2 -f /tmp/work' \
    '!test -f /tmp/work/toc.dat; pg_restore --list /tmp/work | grep -q "TABLE DATA public b"'

exercise "55" "A partial restore violates a foreign key. Recover parent and child rows together." \
    'Inspect pg_restore --list /tmp/backup. Load the parent before the child, in one transaction.' \
    '!sql "CREATE TABLE parent(id int PRIMARY KEY); CREATE TABLE child(id int REFERENCES parent); INSERT INTO parent VALUES(1); INSERT INTO child VALUES(1)"; pg_dump -Fc -f /tmp/backup; sql "TRUNCATE parent,child"' \
    '!{ pg_restore -f - --data-only -t parent /tmp/backup; pg_restore -f - --data-only -t child /tmp/backup; } | psql -X -1 -v ON_ERROR_STOP=1' \
    'SELECT count(*)=1 FROM parent JOIN child USING(id)'
