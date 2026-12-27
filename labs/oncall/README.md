# On-call drills

Run these from the repository root with Docker Compose and just. Each session
creates its own disposable environment and removes it on exit. Save evidence
outside the session. Use `just oncall 101` to play or `just oncall 101 test`
to run the scripted checks for all three latency faults. Substitute 102–105
for the other exercises. The test mode runs the solution and is a fixture
check. Allow a minute for the failover drill, plus any first-time image builds.

## 101 — Slow checkout requests

You receive a latency alert and a measured baseline. A repeatable client
workload runs through PgBouncer. Each session randomly selects a row lock,
a saturated pool or a scan caused by a missing index. The timeout is two
seconds. Start by collecting evidence from both layers.

```sh
pools
db "SELECT pid, application_name, state, wait_event, pg_blocking_pids(pid) FROM pg_stat_activity WHERE backend_type='client backend'"
db "EXPLAIN SELECT payload FROM requests WHERE md5(id::text)=md5('42') FOR UPDATE"
sample
```

`sample` prints one latency in milliseconds. Use `diagnose lock`, `diagnose pool`
or `diagnose plan`. Explain which evidence ruled out the other two. After
submitting, `solution` shows repair commands if needed. Run `check` to verify
the diagnosis and five successful requests with mean latency no greater than
twice the baseline plus 20 ms. Run again for a new random fault.

## 102 — Alert on stale reads

Create `/tmp/alert.sh` in the session. It must print exactly one of
`healthy`, `stale` or `disconnected`. Use `value "SQL"` for the primary and
`svalue "SQL"` for the standby. Inspect `pg_stat_wal_receiver` and the
latest ID in `heartbeat`. A quiet but connected standby with matching
markers should be healthy.

Run `check`. The harness samples an idle standby, pauses replay and writes a
marker, resumes replay, disconnects the standby from its upstream and then
restores the stream. Record the five results. A failed check can be retried
after correcting your script. Use `solution` for an example.

## 103 — Acknowledged write missing after promotion

The lab disconnects the standby and pauses replay, acknowledges a write
on the primary and crashes it. Compare `cat /tmp/receipts` with
`standby "TABLE orders"`. Each receipt contains the order ID and primary
flush position after acknowledgment. Compare these with the last received
and replayed WAL positions. Verify the primary is stopped before promotion.

Resume replay and promote only the standby. Reconcile the recovered orders
against the receipts. Use `loss_report ID hold` with the missing ID to record
a decision to hold new writes until reconciliation. Run `check`. Explain
why resuming replay alone cannot recover WAL that never arrived.

## 104 — Missing archive segment

Compare `cat /tmp/archive-index` with `ls /tmp/archive`. Find the gap and
identify the latest reachable named point in this fixture. Use
`restore_point NAME` to recover a copy from the base backup. Inspect
`/tmp/standby.log` and run `standby "TABLE events"`. Report the missing
segment and selected point using `gap_report SEGMENT NAME`, then run
`check`. A failed restore attempt requires a fresh session.

The index records three named points, each in a different WAL segment.
A later archived file does not establish a continuous recovery path.

## 105 — Retry an ambiguous payment

A client submits a payment and waits for the full response. The lab delays
that response after commit, verifies the payment reached the standby, then
kills the Patroni leader. The same client reconnects through HAProxy. This
models an application that never received a successful result.

Use `psql` to examine `payments` and its unique request key. Write a single
parameterized SQL statement to `/tmp/retry.sql` using `%(key)s` and
`%(amount)s`. Return one payment ID. The client supplies the same request
key and amount on each attempt. Run `check` to retry twice and verify both
responses refer to the same payment and only one charge exists. Use
`solution` to see a working statement. Discuss what would happen if the
same key arrived with a different amount.

## Cleanup after interruption

Normal exit removes the lab containers and volumes. If the launcher itself
is forcibly interrupted, inspect the affected project before removing it.
From the repository root, use the matching command below only for a
disposable session you own.

```sh
docker compose -p dbre-slow -f labs/oncall/slow.yaml down --volumes
docker compose -p dbre-retry -f lessons/07-failover/compose.yaml -f labs/oncall/retry.yaml down --volumes
```
