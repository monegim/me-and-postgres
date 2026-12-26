exercise "56" "A reader can alter rows. Reduce its table privileges to read-only." \
    'Inspect \dp and has_table_privilege' \
    'CREATE ROLE reader LOGIN; CREATE TABLE orders(id int); GRANT ALL ON orders TO reader' \
    'REVOKE ALL ON orders FROM reader; GRANT SELECT ON orders TO reader' \
    'SELECT has_table_privilege('\''reader'\'','\''orders'\'','\''SELECT'\'') AND NOT has_table_privilege('\''reader'\'','\''orders'\'','\''INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'\'')'

exercise "57" "A reporting role can read a table but cannot resolve its schema. Grant the minimum missing privilege." \
    'Check has_schema_privilege' \
    'CREATE ROLE report; CREATE SCHEMA finance; CREATE TABLE finance.bills(id int); GRANT SELECT ON finance.bills TO report' \
    'GRANT USAGE ON SCHEMA finance TO report' \
    'SELECT has_schema_privilege('\''report'\'','\''finance'\'','\''USAGE'\'') AND NOT has_schema_privilege('\''report'\'','\''finance'\'','\''CREATE'\'')'

exercise "58" "New tables are invisible to the analyst. Configure default grants for the owner." \
    'Inspect \ddp and ALTER DEFAULT PRIVILEGES' \
    'CREATE ROLE analyst; CREATE SCHEMA reports' \
    'ALTER DEFAULT PRIVILEGES IN SCHEMA reports GRANT SELECT ON TABLES TO analyst' \
    'SELECT EXISTS(SELECT FROM pg_default_acl WHERE defaclnamespace='\''reports'\''::regnamespace AND defaclacl::text LIKE '\''%analyst=r/%'\'')'

exercise "59" "An application login has superuser privileges. Remove them without disabling login." \
    'Inspect pg_roles' \
    'CREATE ROLE app LOGIN SUPERUSER' \
    'ALTER ROLE app NOSUPERUSER' \
    'SELECT rolcanlogin AND NOT rolsuper FROM pg_roles WHERE rolname='\''app'\'''

exercise "60" "A former contractor can still log in. Disable login while preserving ownership." \
    'Inspect pg_roles and pg_tables' \
    'CREATE ROLE contractor LOGIN; CREATE TABLE work(id int); ALTER TABLE work OWNER TO contractor' \
    'ALTER ROLE contractor NOLOGIN' \
    'SELECT NOT rolcanlogin AND EXISTS(SELECT FROM pg_tables WHERE tableowner='\''contractor'\'') FROM pg_roles WHERE rolname='\''contractor'\'''

exercise "61" "A service account consumes too many connections. Set a limit of three." \
    'Inspect rolconnlimit' \
    'CREATE ROLE worker LOGIN' \
    'ALTER ROLE worker CONNECTION LIMIT 3' \
    'SELECT rolconnlimit=3 FROM pg_roles WHERE rolname='\''worker'\'''

exercise "62" "A reporting account can bypass row security. Restore tenant filtering." \
    'Inspect rolbypassrls and pg_policies' \
    'CREATE ROLE report BYPASSRLS; CREATE TABLE tenants(id int); INSERT INTO tenants VALUES(1),(2); ALTER TABLE tenants ENABLE ROW LEVEL SECURITY; CREATE POLICY own ON tenants USING(id=1); GRANT SELECT ON tenants TO report' \
    'ALTER ROLE report NOBYPASSRLS' \
    '!test "$(value '\''SET ROLE report; SELECT count(*) FROM tenants'\'' | tail -1)" = 1'

exercise "63" "Everyone can execute an internal function. Limit execution to operators." \
    'Inspect \df+ and function ACLs' \
    'CREATE ROLE operators; CREATE FUNCTION internal() RETURNS int LANGUAGE sql AS $$SELECT 1$$' \
    'REVOKE EXECUTE ON FUNCTION internal() FROM PUBLIC; GRANT EXECUTE ON FUNCTION internal() TO operators' \
    'SELECT has_function_privilege('\''operators'\'','\''internal()'\'','\''EXECUTE'\'') AND NOT has_function_privilege(0::oid,'\''internal()'\'','\''EXECUTE'\'')'

exercise "64" "A database allows arbitrary users to create temporary objects. Keep that privilege only for the batch role." \
    'Check database ACLs with \l' \
    'CREATE ROLE batch' \
    'REVOKE TEMP ON DATABASE postgres FROM PUBLIC; GRANT TEMP ON DATABASE postgres TO batch' \
    'SELECT has_database_privilege('\''batch'\'','\''postgres'\'','\''TEMP'\'') AND NOT has_database_privilege(0::oid,'\''postgres'\'','\''TEMP'\'')'

exercise "65" "A service role inherits a privileged group it no longer needs. Revoke membership." \
    'Inspect pg_auth_members and pg_has_role' \
    'CREATE ROLE elevated CREATEDB; CREATE ROLE api LOGIN; GRANT elevated TO api' \
    'REVOKE elevated FROM api' \
    'SELECT NOT pg_has_role('\''api'\'','\''elevated'\'','\''MEMBER'\'')'
