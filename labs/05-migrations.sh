exercise "66" "An import left an identity sequence behind the largest key. Repair it and prove the next insert succeeds." \
    'Inspect pg_get_serial_sequence and setval' \
    'CREATE TABLE items(id serial PRIMARY KEY); INSERT INTO items VALUES(1),(2),(3)' \
    'SELECT setval(pg_get_serial_sequence('\''items'\'','\''id'\''),(SELECT max(id) FROM items))' \
    'SELECT last_value>=3 AND is_called FROM items_id_seq'

exercise "67" "A migration needs to enforce a foreign key on existing rows. Fix the orphan and validate the constraint." \
    'Inspect pg_constraint.convalidated and the missing parent' \
    'CREATE TABLE parent(id int PRIMARY KEY); CREATE TABLE child(id int); INSERT INTO child VALUES(7); ALTER TABLE child ADD CONSTRAINT fk FOREIGN KEY(id) REFERENCES parent NOT VALID' \
    'INSERT INTO parent VALUES(7); ALTER TABLE child VALIDATE CONSTRAINT fk' \
    'SELECT convalidated FROM pg_constraint WHERE conname='\''fk'\'''

exercise "68" "A staged NOT NULL rollout has one missing value. Backfill it with zero and enforce the constraint." \
    'Inspect pg_attribute.attnotnull' \
    'CREATE TABLE balance(amount int); INSERT INTO balance VALUES(NULL),(1)' \
    'UPDATE balance SET amount=0 WHERE amount IS NULL; ALTER TABLE balance ALTER COLUMN amount SET NOT NULL' \
    'SELECT attnotnull AND (SELECT sum(amount)=1 AND count(*)=2 FROM balance) FROM pg_attribute WHERE attrelid='\''balance'\''::regclass AND attname='\''amount'\'''

exercise "69" "A migration would overflow a 32-bit counter. Widen it without losing the current value." \
    'Check pg_typeof and the maximum integer value' \
    'CREATE TABLE hits(n int); INSERT INTO hits VALUES(2147483647)' \
    'ALTER TABLE hits ALTER COLUMN n TYPE bigint' \
    'SELECT pg_typeof(n)='\''bigint'\''::regtype AND n=2147483647 FROM hits'

exercise "70" "An application expects a column renamed during deployment. Restore compatibility using a view named legacy." \
    'Expose old_name from the new column without changing the table' \
    'CREATE TABLE customers(new_name text); INSERT INTO customers VALUES('\''Alex'\'')' \
    'CREATE VIEW legacy AS SELECT new_name AS old_name FROM customers' \
    'SELECT old_name='\''Alex'\'' FROM legacy'

exercise "71" "An online primary-key rollout already built a unique index. Attach it as the primary key." \
    'Use ADD CONSTRAINT ... PRIMARY KEY USING INDEX' \
    'CREATE TABLE tokens(id int NOT NULL); CREATE UNIQUE INDEX tokens_key ON tokens(id)' \
    'ALTER TABLE tokens ADD CONSTRAINT tokens_key PRIMARY KEY USING INDEX tokens_key' \
    'SELECT indisprimary FROM pg_index WHERE indexrelid='\''tokens_key'\''::regclass'

exercise "72" "A partition is staged separately. Attach it to the parent for the range 100 through 199." \
    'Check the existing bounds with pg_get_expr' \
    'CREATE TABLE events(id int) PARTITION BY RANGE(id); CREATE TABLE next_batch(id int CHECK(id>=100 AND id<200)); INSERT INTO next_batch VALUES(101)' \
    'ALTER TABLE events ATTACH PARTITION next_batch FOR VALUES FROM (100) TO (200)' \
    'SELECT count(*)=1 FROM events WHERE id=101'

exercise "73" "A migrated view still references the legacy source. Redirect it to the replacement table." \
    'Inspect pg_get_viewdef and use CREATE OR REPLACE VIEW' \
    'CREATE TABLE old_data AS SELECT 1 id; CREATE TABLE new_data AS SELECT 2 id; CREATE VIEW current_data AS SELECT id FROM old_data' \
    'CREATE OR REPLACE VIEW current_data AS SELECT id FROM new_data' \
    'SELECT id=2 FROM current_data'

exercise "74" "A restored database is missing the extension that the application uses for case-insensitive identifiers. Install citext." \
    'Inspect pg_available_extensions' \
    'SELECT 1' \
    'CREATE EXTENSION citext' \
    'SELECT '\''ABC'\''::citext='\''abc'\''::citext'

exercise "75" "A logical migration lost a database-level timezone override. Restore UTC for new sessions." \
    'Compare SHOW timezone with pg_db_role_setting' \
    'ALTER DATABASE postgres SET timezone='\''Europe/Paris'\''' \
    'ALTER DATABASE postgres SET timezone='\''UTC'\''' \
    'SELECT current_setting('\''TimeZone'\'')='\''UTC'\'''
