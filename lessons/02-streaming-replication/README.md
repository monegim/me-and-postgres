# Lesson 2 — Streaming replication

Start from the repository root with `just replica-up`. This starts PostgreSQL
18, enables a replication login, and uses `pg_basebackup -R` to seed a physical
standby on its first start. The primary keeps your lesson 1 data.

## 1. Identify the roles

Run `just psql` and then `just psql replica` in another terminal. In each session run

```sql
SELECT pg_is_in_recovery();
```

Expect `f` on the primary and `t` on the standby.

## 2. Watch a write arrive

On the primary run

```sql
CREATE TABLE IF NOT EXISTS messages (body text);
INSERT INTO messages VALUES ('Hello from the primary');
```

On the standby run `SELECT * FROM messages;`. Repeat after a moment if needed.
Replication is asynchronous. Try inserting a row there and observe the
read-only error.

## 3. Inspect the stream

Run `just replication` in a shell. Look for `streaming` and compare
`sent_lsn` with `replay_lsn`. Matching positions mean the standby has replayed
the WAL sent at that instant.

## 4. Restart

Run `just down`, then `just replica-up`. Check the rows again. The standby
reuses its own volume. This lab has no replication slot, so a long outage
can leave the standby missing WAL that the primary has recycled. In that case,
rebuild the standby from a fresh base backup.

Deletes also replicate. Keep backups for recovery. Promotion is manual.
