# Lesson 6 — Rehearse a major upgrade

Move a small application database from PostgreSQL 16 to 18 using a
logical dump and restore. Both servers run in a separate Compose project
with private volumes. Run all commands from the repository root.

## 1. Plan the cutover

Run `just upgrade up` and `just upgrade status`. Verify that the source has
the orders table and the target is empty. The fixture contains 1,000 orders
and a login with read and insert access. Record the version, row count,
latest ID and application grants. Take a source baseline with

```sh
docker compose -f lessons/06-upgrade/compose.yaml exec source psql -U postgres -d app
```

In psql use `\dp orders`, `\d orders`, and `SELECT count(*), max(id) FROM orders;`.
Exit with `\q`. Simulate a write freeze by making no changes on the source
until validation finishes. In a real migration, coordinate this with the
application owner and verify that writers have drained.

## 2. Migrate and validate

Time `just upgrade migrate`. The PostgreSQL 18 client reads the older server.
The script recreates the fixture login, restores the database in a single
transaction and collects planner statistics. The target must be empty.

Run `just upgrade check`. Compare the two row counts and ordered fingerprints.
The check also verifies the identity sequence and connects through the
application login to write a test row. The row rolls back. The sequence
still advances, so repeated checks can leave gaps.

## 3. Practice a failed cutover

After a successful check, simulate an unexpected late write on the source.

```sh
docker compose -f lessons/06-upgrade/compose.yaml exec source psql -U postgres -d app -c "INSERT INTO orders(label) VALUES ('late-write')"
just upgrade check
```

The check should fail. Record the missing row and decline cutover. The
source remains authoritative. If the new system had already accepted
writes, switching back could lose them. Reconcile those writes before
routing traffic back.

For a fresh run, `just upgrade clean` deletes both disposable volumes.
Keep the target running for Lesson 8.

[PostgreSQL upgrade methods](https://www.postgresql.org/docs/18/upgrading.html)
