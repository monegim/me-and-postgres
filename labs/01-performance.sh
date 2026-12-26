exercise "01" "Point lookup scans 30,000 orders. Make the lookup use an index." \
    'EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM orders WHERE id=123' \
    'CREATE TABLE orders AS SELECT i id FROM generate_series(1,30000)i; ANALYZE orders' \
    'CREATE INDEX ON orders(id)' \
    '!value "EXPLAIN SELECT * FROM orders WHERE id=123" | grep "Index Only Scan" >/dev/null'

exercise "02" "A queue poll sorts all pending jobs. Index only pending jobs in arrival order." \
    'Look at pg_indexes and EXPLAIN SELECT id FROM jobs WHERE pending ORDER BY id LIMIT 5' \
    'CREATE TABLE jobs AS SELECT i id,i%100=0 pending FROM generate_series(1,30000)i; ANALYZE jobs' \
    'CREATE INDEX ON jobs(id) WHERE pending' \
    'SELECT EXISTS(SELECT FROM pg_index WHERE indrelid='\''jobs'\''::regclass AND indpred IS NOT NULL AND indkey[0]=1)'

exercise "03" "Case-insensitive email lookups ignore the existing index. Fix the access path." \
    'EXPLAIN SELECT * FROM users WHERE lower(email)='\''u1'\''' \
    'CREATE TABLE users AS SELECT '\''U'\''||i email FROM generate_series(1,20000)i; CREATE INDEX ON users(email); ANALYZE users' \
    'CREATE INDEX ON users(lower(email))' \
    '!value "EXPLAIN SELECT * FROM users WHERE lower(email)='\''u1'\''" | grep "Index Scan" >/dev/null'

exercise "04" "Recent events for one tenant require a sort. Support tenant equality and descending time." \
    'Inspect the plan for SELECT ts FROM events WHERE tenant=42 ORDER BY ts DESC LIMIT 10' \
    'CREATE TABLE events AS SELECT i%100 tenant,i ts FROM generate_series(1,30000)i; ANALYZE events' \
    'CREATE INDEX ON events(tenant,ts DESC)' \
    '!value "EXPLAIN SELECT ts FROM events WHERE tenant=42 ORDER BY ts DESC LIMIT 10" | grep "Index Only Scan" >/dev/null'

exercise "05" "A bulk load left the planner without column statistics. Refresh the estimates." \
    'Check pg_stats for readings' \
    'CREATE TABLE readings AS SELECT i%7 sensor FROM generate_series(1,5000)i' \
    'ANALYZE readings' \
    'SELECT EXISTS(SELECT FROM pg_stats WHERE tablename='\''readings'\'' AND n_distinct=7)'

exercise "06" "A skewed distribution needs finer statistics for one column. Set its target to 500 and collect stats." \
    'Inspect pg_attribute.attstattarget' \
    'CREATE TABLE skew AS SELECT i%1000 code FROM generate_series(1,10000)i' \
    'ALTER TABLE skew ALTER COLUMN code SET STATISTICS 500; ANALYZE skew' \
    'SELECT attstattarget=500 AND EXISTS(SELECT FROM pg_stats WHERE tablename='\''skew'\'') FROM pg_attribute WHERE attrelid='\''skew'\''::regclass AND attname='\''code'\'''

exercise "07" "Two correlated columns produce bad estimates. Collect dependency statistics." \
    'Check pg_stats_ext and CREATE STATISTICS' \
    'CREATE TABLE locations AS SELECT i%100 city,i%100 region FROM generate_series(1,10000)i; ANALYZE locations' \
    'CREATE STATISTICS city_region (dependencies) ON city,region FROM locations; ANALYZE locations' \
    'SELECT EXISTS(SELECT FROM pg_stats_ext WHERE tablename='\''locations'\'' AND dependencies IS NOT NULL)'

exercise "08" "A sort spills to disk. Set a database-local memory budget that keeps this 20,000-row sort in RAM." \
    'EXPLAIN ANALYZE SELECT * FROM sortme ORDER BY body; inspect Sort Method' \
    'CREATE TABLE sortme AS SELECT md5(i::text) body FROM generate_series(1,20000)i; ALTER DATABASE postgres SET work_mem='\''64kB'\''' \
    'ALTER DATABASE postgres SET work_mem='\''4MB'\''' \
    '!value "EXPLAIN ANALYZE SELECT * FROM sortme ORDER BY body" | grep "quicksort"'

exercise "09" "A covering index still visits the heap. Restore visibility map coverage." \
    'Inspect Heap Fetches in EXPLAIN ANALYZE SELECT id FROM scans WHERE id=42' \
    'CREATE TABLE scans AS SELECT i id FROM generate_series(1,10000)i; CREATE INDEX ON scans(id); ANALYZE scans' \
    'VACUUM scans' \
    '!value "EXPLAIN ANALYZE SELECT id FROM scans WHERE id=42" | grep "Heap Fetches: 0"'

exercise "10" "A deleted batch left dead tuples. Reclaim space for reuse without rewriting the table." \
    'Check pg_stat_user_tables and run plain VACUUM' \
    '!sql "CREATE TABLE history AS SELECT i id FROM generate_series(1,10000)i; DELETE FROM history WHERE id<5000"; sql "SELECT pg_stat_force_next_flush()"' \
    'VACUUM history' \
    'SELECT vacuum_count>0 AND n_dead_tup=0 FROM pg_stat_user_tables WHERE relname='\''history'\'''

exercise "11" "A hot table has autovacuum disabled. Enable it and lower the vacuum scale factor to 0.02." \
    'Check pg_class.reloptions' \
    'CREATE TABLE hot(id int) WITH (autovacuum_enabled=false)' \
    'ALTER TABLE hot SET (autovacuum_enabled=true,autovacuum_vacuum_scale_factor=0.02)' \
    'SELECT reloptions @> ARRAY['\''autovacuum_enabled=true'\'','\''autovacuum_vacuum_scale_factor=0.02'\''] FROM pg_class WHERE relname='\''hot'\'''

exercise "12" "An update-heavy table needs free space on new pages. Set fillfactor to 70." \
    'Inspect table storage parameters' \
    'CREATE TABLE counters(id int, hits int)' \
    'ALTER TABLE counters SET (fillfactor=70)' \
    'SELECT '\''fillfactor=70'\''=ANY(reloptions) FROM pg_class WHERE relname='\''counters'\'''

exercise "13" "A redundant index doubles write work. Keep the primary key and remove the duplicate." \
    'Inspect pg_indexes for invoices' \
    'CREATE TABLE invoices(id int PRIMARY KEY); CREATE INDEX extra ON invoices(id)' \
    'DROP INDEX extra' \
    'SELECT count(*)=1 AND bool_and(indisprimary) FROM pg_index WHERE indrelid='\''invoices'\''::regclass'

exercise "14" "A failed concurrent build left an invalid unique index. Resolve the duplicate and rebuild it." \
    'Inspect pg_index.indisvalid and duplicate keys' \
    '!sql "CREATE TABLE codes(id int); INSERT INTO codes VALUES(1),(1)"; sql "CREATE UNIQUE INDEX CONCURRENTLY codes_u ON codes(id)" || true' \
    '!sql "DELETE FROM codes WHERE ctid=(SELECT min(ctid) FROM codes)"; sql "REINDEX INDEX codes_u"' \
    'SELECT indisvalid AND indisunique FROM pg_index WHERE indexrelid='\''codes_u'\''::regclass'

exercise "15" "A child table lacks an index for parent deletes. Index the foreign key." \
    'Check pg_constraint and pg_indexes' \
    'CREATE TABLE parents(id int PRIMARY KEY); CREATE TABLE children(parent_id int REFERENCES parents)' \
    'CREATE INDEX ON children(parent_id)' \
    'SELECT EXISTS(SELECT FROM pg_index WHERE indrelid='\''children'\''::regclass AND indkey[0]=1)'

exercise "16" "A time-series table needs a compact range index. Use BRIN on the ordered timestamp column." \
    'Inspect pg_am and correlation in pg_stats' \
    'CREATE TABLE telemetry AS SELECT i ts FROM generate_series(1,50000)i; ANALYZE telemetry' \
    'CREATE INDEX ON telemetry USING brin(ts)' \
    'SELECT EXISTS(SELECT FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid JOIN pg_am a ON a.oid=c.relam WHERE i.indrelid='\''telemetry'\''::regclass AND a.amname='\''brin'\'')'

exercise "17" "JSON containment queries scan every document. Add a GIN index for @>." \
    'EXPLAIN SELECT * FROM docs WHERE body @> '\''{"id":9}'\''' \
    'CREATE TABLE docs AS SELECT jsonb_build_object('\''id'\'',i) body FROM generate_series(1,15000)i; ANALYZE docs' \
    'CREATE INDEX ON docs USING gin(body jsonb_path_ops)' \
    '!value "EXPLAIN SELECT * FROM docs WHERE body @> '\''{\"id\":9}'\''" | grep "Bitmap Index Scan" >/dev/null'

exercise "18" "A database override disables sequential scans. Remove it and verify a fresh session." \
    'SHOW enable_seqscan; inspect pg_db_role_setting' \
    'ALTER DATABASE postgres SET enable_seqscan=off' \
    'ALTER DATABASE postgres RESET enable_seqscan' \
    'SELECT current_setting('\''enable_seqscan'\'')='\''on'\'''

exercise "19" "A partitioned table has no destination for the next month. Add February and verify routing." \
    'Inspect pg_partition_tree and partition bounds' \
    'CREATE TABLE metrics(day date) PARTITION BY RANGE(day); CREATE TABLE jan PARTITION OF metrics FOR VALUES FROM ('\''2026-01-01'\'') TO ('\''2026-02-01'\'')' \
    'CREATE TABLE feb PARTITION OF metrics FOR VALUES FROM ('\''2026-02-01'\'') TO ('\''2026-03-01'\'')' \
    '!value "BEGIN; INSERT INTO metrics VALUES ('\''2026-02-14'\'') RETURNING tableoid::regclass; ROLLBACK" | grep -qx feb'

exercise "20" "The planner cannot prune partitions. Restore pruning for new connections." \
    'SHOW enable_partition_pruning' \
    'CREATE TABLE logs(id int) PARTITION BY RANGE(id); CREATE TABLE low PARTITION OF logs FOR VALUES FROM (0) TO (100); CREATE TABLE high PARTITION OF logs FOR VALUES FROM (100) TO (200); ALTER DATABASE postgres SET enable_partition_pruning=off' \
    'ALTER DATABASE postgres RESET enable_partition_pruning' \
    '!value "EXPLAIN SELECT * FROM logs WHERE id=5" | grep "Scan on low" && ! value "EXPLAIN SELECT * FROM logs WHERE id=5" | grep "Scan on high"'
