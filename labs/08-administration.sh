exercise "91" "A restart lost a logging change. Configure a persistent slow statement threshold of 250 ms and reload." \
    'Inspect pg_settings.source and pg_file_settings' \
    'SELECT 1' \
    '!sql "ALTER SYSTEM SET log_min_duration_statement='\''250ms'\''"; sql "SELECT pg_reload_conf()"' \
    '!wait_for "SELECT setting='\''250'\'' AND source='\''configuration file'\'' FROM pg_settings WHERE name='\''log_min_duration_statement'\''"'

exercise "92" "A typo in a configuration file prevents a clean reload. Find and remove the bad entry." \
    'Inspect pg_file_settings.sourcefile, sourceline and error' \
    '!echo "shared_bufffers=128MB" >> "$PGDATA/postgresql.conf"; sql "SELECT pg_reload_conf()"' \
    '!sed -i "/^shared_bufffers=/d" "$PGDATA/postgresql.conf"; sql "SELECT pg_reload_conf()"' \
    'SELECT NOT EXISTS(SELECT FROM pg_file_settings WHERE error IS NOT NULL)'

exercise "93" "A slow client holds idle transactions open. Set a 30-second timeout for the service role only." \
    'Inspect pg_db_role_setting and use ALTER ROLE' \
    'CREATE ROLE api LOGIN' \
    'ALTER ROLE api SET idle_in_transaction_session_timeout='\''30s'\''' \
    '!test "$(PGUSER=api value '\''SHOW idle_in_transaction_session_timeout'\'')" = 30s'

exercise "94" "A database must be quarantined for maintenance. Block new logins without dropping it." \
    'Inspect pg_database.datallowconn' \
    '!createdb maintenance' \
    'ALTER DATABASE maintenance ALLOW_CONNECTIONS false' \
    'SELECT NOT datallowconn FROM pg_database WHERE datname='\''maintenance'\'''

exercise "95" "An unexpected role owns the reporting database. Transfer ownership to the dedicated owner." \
    'Check pg_database.datdba using pg_get_userbyid' \
    '!sql "CREATE ROLE reporting_owner; CREATE ROLE temp_owner"; createdb -O temp_owner reporting' \
    'ALTER DATABASE reporting OWNER TO reporting_owner' \
    'SELECT pg_get_userbyid(datdba)='\''reporting_owner'\'' FROM pg_database WHERE datname='\''reporting'\'''

exercise "96" "A service cannot resolve objects in its schema. Set the role search path to app, then pg_catalog." \
    'Use a fresh session as service and inspect current_schemas(false)' \
    'CREATE SCHEMA app; CREATE ROLE service LOGIN; GRANT USAGE ON SCHEMA app TO service' \
    'ALTER ROLE service SET search_path=app,pg_catalog' \
    '!test "$(PGUSER=service value '\''SELECT current_schemas(false)'\'')" = "{app,pg_catalog}"'

exercise "97" "A data directory needs a physical consistency check. Stop cleanly and enable data checksums offline." \
    'Use pg_checksums --enable with $PGDATA, then restart' \
    '!stop; pg_checksums --disable -D "$PGDATA"; start' \
    '!stop; pg_checksums --enable -D "$PGDATA"; start' \
    'SELECT current_setting('\''data_checksums'\'')='\''on'\'''

exercise "98" "Investigate a growing relation. Produce a descending inventory of user tables by total bytes in /tmp/work." \
    'Use pg_total_relation_size and value. Output table name and integer bytes, one row per table.' \
    'CREATE TABLE small AS SELECT 1 id; CREATE TABLE large AS SELECT i id FROM generate_series(1,10000)i' \
    '!value "SELECT relname,pg_total_relation_size(relid) FROM pg_stat_user_tables ORDER BY 2 DESC" > /tmp/work' \
    '!test -s /tmp/work; diff -u /tmp/work <(value "SELECT relname,pg_total_relation_size(relid) FROM pg_stat_user_tables ORDER BY 2 DESC")'

exercise "99" "A monitoring login lacks access to other sessions. Grant read-only access to statistics without superuser." \
    'Inspect pg_read_all_stats and pg_has_role' \
    'CREATE ROLE observer LOGIN' \
    'GRANT pg_read_all_stats TO observer' \
    'SELECT pg_has_role('\''observer'\'','\''pg_read_all_stats'\'','\''MEMBER'\'') AND NOT rolsuper FROM pg_roles WHERE rolname='\''observer'\'''

exercise "100" "A batch login needs a lower memory budget. Set work_mem to 2 MB for this role in this database only." \
    'Inspect pg_db_role_setting and check a new session' \
    'CREATE ROLE batch LOGIN' \
    'ALTER ROLE batch IN DATABASE postgres SET work_mem='\''2MB'\''' \
    '!test "$(PGUSER=batch value '\''SHOW work_mem'\'')" = 2MB; test "$(value '\''SHOW work_mem'\'')" = 4MB'
