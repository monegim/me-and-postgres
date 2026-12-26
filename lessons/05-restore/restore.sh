set -eu -o pipefail
directory=$1
target="dbre_restored_$$"
test -s "$directory/expected.txt"
docker compose exec -T postgres pg_restore --list < "$directory/backup.dump" > /dev/null
echo "Restore target: $target"
SECONDS=0
docker compose exec -T postgres createdb -U postgres "$target"
docker compose exec -T postgres pg_restore -U postgres --single-transaction -d "$target" < "$directory/backup.dump"
docker compose exec -T postgres psql -X -U postgres -At -d "$target" \
    -c 'SELECT * FROM recovery_markers ORDER BY id' | tee /dev/stderr | diff -u "$directory/expected.txt" -
echo "Snapshot verified in $SECONDS seconds"
