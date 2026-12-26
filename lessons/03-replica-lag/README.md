# Lesson 3 — Diagnose stale reads

Allow 15 minutes. Use the local PostgreSQL 18 lab with Docker Compose, just
and a host `psql` client. Run commands from the repository root. The probe
script writes one marker per call and checks both published ports.

## 1. Establish a baseline

```sh
just replica-up
just probe write
just probe read
just replication
```

Record the time, the latest marker on each port and the WAL positions.
Repeat the read until the IDs match. Port 5432 should report `standby = f`
and 5433 should report `t`. Stop if the roles differ or streaming is missing.

## 2. Simulate an incident

A client reports that an acknowledged write is missing from a subsequent read.
The primary can still accept writes. Only the local replica will serve stale
data. Keep this exercise under two minutes. If you interrupt it, run
`just lag-stop` immediately. Paused replay can consume disk as WAL arrives.

```sh
just lag-start
just probe write
just status
just probe read
just replication
```

If both IDs match, write another marker after the pause takes effect.
Take two samples of `just replication`. Which position moves? What would
you tell an application owner who needs read-after-write consistency?

## 3. Locate the delay

Compare `sent_lsn` with `flush_lsn` to see how much sent WAL the standby
has yet to confirm as flushed. Compare `flush_lsn` with `replay_lsn` to
see how much flushed WAL still needs applying. The latter gap is
`pending_bytes`. These are byte counts. A single sample cannot tell you
how long catch-up will take.

Check the standby directly with `just psql replica` and run

```sql
SELECT pg_get_wal_replay_pause_state();
```

If the state is `pause requested`, check again. If it is `not paused`,
inspect `just logs replica` for receiver or recovery errors.

## 4. Recover and verify

Exit psql with `\q`. Resume replay and check both the database and client path.

```sh
just lag-stop
just replication
just probe read
```

Repeat the checks for up to 30 seconds. Success means streaming, zero
pending bytes on this idle lab, and the same latest marker on both ports.
If the gap persists, inspect replica logs and check whether replay advances.
Keep freshness-sensitive reads on the primary until the replica catches up.

## 5. Write a short incident note

Record the first stale read, affected endpoint, evidence, mitigation and
first confirmed fresh read. Explain why a TCP health check missed the issue.
Propose a freshness check and describe what it should report during idle periods.

<details>
<summary>Worked example from the lab</summary>

The primary returned marker 3 and the standby returned 2. Streaming continued
and the sent and flushed positions matched. Replay was 112 bytes behind.
The standby had received the change but had yet to apply it. After resuming
replay both endpoints returned 3. A client that needs immediate visibility
can read from the primary during the delay.
</details>

## References

- [PostgreSQL 18 replication statistics](https://www.postgresql.org/docs/18/monitoring-stats.html#MONITORING-PG-STAT-REPLICATION-VIEW)
- [PostgreSQL 18 recovery controls](https://www.postgresql.org/docs/18/functions-admin.html#FUNCTIONS-RECOVERY-CONTROL)
- [PostgreSQL 18 standby setup and monitoring](https://www.postgresql.org/docs/18/warm-standby.html) — compare the standby configuration with lesson 2 and trace where WAL is delayed.
