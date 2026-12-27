# PostgreSQL DBRE course

Your goal is to take a database from a known-good state through a failure,
justify a recovery decision and prove that the application works again.
This course assumes basic SQL and shell skills. The practical work runs on
your machine. No subscription or external lab service is required.

## Set up

Install Docker with Compose and just. Use a host PostgreSQL client for the
stale-read and failover exercises and Ansible for the last module. Run these
commands from the repository root.

```sh
docker compose version
docker info --format '{{.ServerVersion}}'
just --list
psql --version
ansible-playbook --version
```

[Shared lessons](README.md) keep data between sessions. [Isolated exercises](labs/README.md)
use `just lab ID` and discard the environment when you exit. [Under the Hood
incidents](labs/under-the-hood/README.md) use `just incident ID` and have
their own volumes. The same number can identify different exercises in the
two catalogs. Run `just down` when you finish the shared lessons.

## How to work through a module

1. Read the background material and run the guided exercise.
2. Attempt the listed labs before opening solutions. Use `hint` if needed.
3. Save a baseline, failure evidence and recovery evidence in your own copy
   of the [workbook](WORKBOOK.md). Run `check` in an isolated shell or
   `just incident ID check` for a Compose incident.
4. Repeat the assessment from a fresh environment without hints. Explain
   what would change your diagnosis. Move on when you can meet the exit test.

The core route below samples the catalog. For full practice, finish the other
IDs in each range and the two challenges in each imported incident. An
automated solution run verifies the fixtures. It does not assess your skills.

## Core route

| Module | Guided practice | Exit test |
| --- | --- | --- |
| 1. Cluster lifecycle | [Basics](lessons/01-basics/README.md), labs 91–100 | Distinguish a reload from a restart. Identify the effective setting and its source. Verify a fresh login after changing a database default. |
| 2. Maintenance and performance | Labs 01–20, incidents 03, 04 and 07 | Show why dead rows, index bloat and transaction age require different responses. Capture a before-and-after plan and explain the lock cost of the repair. |
| 3. Concurrency and capacity | [Blocked migration](lessons/04-locks/README.md), incidents 05 and 06, labs 76–85 | Trace a blocking chain. Then diagnose a saturated pool with idle PostgreSQL capacity. Verify a new connection through the pooler. |
| 4. Physical replication | [Streaming](lessons/02-streaming-replication/README.md), [stale reads](lessons/03-replica-lag/README.md), labs 21–30 and 38–40, incidents 01 and 02 | Locate the delay using WAL positions. Explain the effect of removing a slot. Prove the standby caught up through a client read. |
| 5. Logical replication | Labs 31–37 and incident 08 | Identify the conflicting record, restore the apply worker, and verify that the subsequent write arrived. Explain the cost of skipping the transaction. |
| 6. Recovery | [Restore drill](lessons/05-restore/README.md), labs 41–55 | Detect a damaged backup. Recover a named point before a delete. Compare the restored records with the expected state and measure recovery time. |
| 7. Access control | Labs 56–65 | Demonstrate a permitted operation and a denied operation as the application role. Check the effect of inherited and default privileges. |
| 8. Upgrades | Labs 66–75 and [major upgrade](lessons/06-upgrade/README.md) | Validate a 16-to-18 migration. Introduce a late write and explain why it blocks cutover. Identify the last safe rollback point. |
| 9. Availability | [Patroni and HAProxy](lessons/07-failover/README.md), lab 86 | Observe a leader change through the client endpoint. Confirm that the old leader rejoins as a replica and the marker survives. |
| 10. Automation | Labs 87–90 and [Ansible](lessons/08-automation/README.md) | Demonstrate that dry runs leave the setting untouched, a second apply is a no-op, and drift is detected on the next run. |

## On-call practice

Use the [five on-call drills](labs/oncall/README.md) after the core route.
Start with `just oncall 101` and diagnose the latency alert before viewing
the solution. For the recovery drills record which writes were confirmed,
which were lost and which had an unknown outcome. Reconcile each with the
database before deciding whether a retry is safe.

## Final assessment

Use a fresh [failover lab](lessons/07-failover/README.md). Set a practice
objective of restoring writes within 60 seconds with no lost **confirmed
marker**. This is a target for this drill. Asynchronous replication can
lose acknowledged writes.

1. Establish the leader, timeline, WAL state and application endpoint.
   Record the marker and confirm it has replayed. Start the timed probe.
2. Have a partner stop the leader, or trigger the crash yourself. Record
   the first failed connection, the first fresh successful connection and
   the new server address. Preserve evidence of any failed probe.
3. Confirm the marker, write a second one and rejoin the old primary.
   Verify the new timeline and streaming state. If there is a mismatch,
   stop and investigate before declaring recovery.
4. Produce a short incident report. Distinguish the recovery time observed
   by the client from time to full redundancy. Explain what your marker
   proves and what it cannot prove about other transactions.
5. Repeat with [lab 51](labs/03-recovery.sh) to recover from an accidental
   delete. Explain why promoting a replica after a replicated deletion would
   leave the deletion in place. Record the restore point and the exact records
   that survived.

Pass when you can demonstrate both recoveries without hints, account for
any missing data, and give a defensible decision about resuming writes.
If the timing goal is missed, retain the evidence and explain the delay
before repeating the exercise.

## Reading and scope

The [PGFleetOps public course outline](https://pgfleetops.com/academy)
and [LabEx PostgreSQL index](https://github.com/labex-labs/postgresql-practice-labs)
informed the coverage. The local exercises are original, with the separately
credited Under the Hood incidents. The focus is operating PostgreSQL.
The lab uses synthetic workloads, a single local coordination service
and isolated credentials. It does not model a multi-region deployment.

Use the PostgreSQL 18 manuals for [monitoring](https://www.postgresql.org/docs/18/monitoring-stats.html),
[maintenance](https://www.postgresql.org/docs/18/routine-vacuuming.html),
[standbys](https://www.postgresql.org/docs/18/warm-standby.html) and
[point-in-time recovery](https://www.postgresql.org/docs/18/continuous-archiving.html).
