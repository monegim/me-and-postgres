set -eu
directory=$(mktemp -d /tmp/dbre-restore.XXXXXXXX)
source_db="dbre_source_$$"
echo "Source: $source_db"
echo "Backup directory: $directory"
docker compose exec -T postgres createdb -U postgres "$source_db"
docker compose exec -T postgres psql -X -U postgres -v ON_ERROR_STOP=1 -d "$source_db" <<'SQL'
CREATE TABLE recovery_markers (id integer PRIMARY KEY, label text);
INSERT INTO recovery_markers VALUES (1, 'before backup');
SQL
docker compose exec -T postgres pg_dump -U postgres -Fc "$source_db" > "$directory/backup.dump"
docker compose exec -T postgres psql -X -U postgres -At -d "$source_db" \
    -c 'SELECT * FROM recovery_markers ORDER BY id' > "$directory/expected.txt"
docker compose exec -T postgres psql -X -U postgres -v ON_ERROR_STOP=1 -d "$source_db" \
    -c "INSERT INTO recovery_markers VALUES (2, 'after backup')" \
    -c 'TABLE recovery_markers'
echo "Run: just restore-lab $directory"
