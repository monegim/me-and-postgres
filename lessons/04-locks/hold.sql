SET application_name = 'lab-reader';
CREATE TABLE IF NOT EXISTS dbre_lock_demo (id integer);
BEGIN;
LOCK TABLE dbre_lock_demo IN ACCESS SHARE MODE;
SELECT pg_backend_pid() AS reader_pid;
SELECT pg_sleep(60);
COMMIT;
