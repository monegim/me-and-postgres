# me-and-postgres

Run `just` from the repository root to list commands. You need Docker Compose
and [just](https://just.systems/).

## Start here

Follow the [DBRE course](COURSE.md) for a guided sequence, practical assessments
and a final failover exercise. Use the [workbook](WORKBOOK.md) to record
evidence. The course runs locally and requires no paid account.

## Learning path

1. [Basics](lessons/01-basics/README.md) — run `just up` and practice SQL and persistence.
2. [Streaming replication](lessons/02-streaming-replication/README.md) — run
   `just replica-up` to add a read-only standby to the same database.
3. [Diagnose stale reads](lessons/03-replica-lag/README.md) — investigate a healthy standby that falls behind.
4. [Blocked migration](lessons/04-locks/README.md) — trace a lock queue and retry safely.
5. [Restore drill](lessons/05-restore/README.md) — measure recovery time and verify a logical backup.
6. [100 isolated DBRE exercises](labs/README.md) — practice point-in-time recovery, promotion and incident response.
7. [Eight Under the Hood incidents](labs/under-the-hood/README.md) — run `just incident 05` for an idle transaction blocking writes.
8. [Major upgrade](lessons/06-upgrade/README.md) — migrate from PostgreSQL 16 to 18.
9. [Failover](lessons/07-failover/README.md) — follow a leader change through HAProxy.
10. [Automation](lessons/08-automation/README.md) — detect and correct configuration drift with Ansible.
11. [On-call drills](labs/oncall/README.md) — diagnose slow requests, test alerts and recover from ambiguous writes.

The 100 isolated exercises and five on-call drills use the repository's [Apache 2.0 license](LICENSE). Run
`just labs` to list them and `just lab 51` to recover from an accidental delete.
They run in disposable containers independent of the shared Compose lab.

The imported MIT-licensed incidents use PostgreSQL 16 and their own Compose
projects. Run `just incident 05 check` after a repair and `just incident 05 clean`
to remove that lab's containers and volumes.

Use one numbered directory per lesson. Keep related exercises in sections of
its README. Add scripts or SQL beside the exercise that uses them. Keep the
shared Dockerfile, Compose file and Justfile at the root.

Commit each working lesson on `main`. Use a branch for an experiment you
might discard. Git branches share Docker volumes in the same Compose project.
For a separate lab, set `COMPOSE_PROJECT_NAME` and stop the first lab before
reusing its ports.

## Daily commands

| Command | Purpose |
| --- | --- |
| `just status` | Check container health |
| `just logs` | Follow both logs. Add `replica` or `postgres` to filter |
| `just psql` | Connect to the primary on localhost port 5432 |
| `just psql replica` | Connect to the standby on localhost port 5433 |
| `just replication` | Inspect streaming and WAL positions |
| `just down` | Remove containers and preserve both volumes |

The lab uses local-only ports and simple passwords. To erase **all lab data**
including both volumes, run `docker compose --profile replication down --volumes`.
