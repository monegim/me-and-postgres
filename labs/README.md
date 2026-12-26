# PostgreSQL 18 reliability exercises

These 100 original exercises run locally with Docker and just. The repository's
[Apache 2.0 license](../LICENSE) applies. The public [PGFleetOps Academy
overview](https://pgfleetops.com/academy) informed the topic areas and counts.
The scenarios, fixtures and solutions were written for this repository.

## Start a session

From the repository root, run `just labs` to see the catalog. Pick an
ID and run `just lab 76` for the connection exhaustion incident. Docker pulls
the official `postgres:18` image if needed. No host PostgreSQL client is needed.

Each session runs in a disposable container with no network, published ports,
host directories or Compose volumes. It uses up to 768 MB of memory and two
CPUs. The database listens on a local Unix socket inside the container.
The shell runs as the container's postgres user and connects as the database
superuser. **Exit discards all changes.** Run the same command again for a
fresh environment.

## Work the incident

At the lab prompt, run `task` to repeat the objective. Before changing anything,
record the affected service, a symptom and a baseline measurement. Use `hint`
if you need a diagnostic starting point. Run `check` after your change.
A successful check prints `PASS` and the ID. If it fails, inspect the error
or run `echo $?` immediately. Use `solution` to print a working approach.
It does not execute the commands.

For example, in lab 76, compare the connection counts before and after the
repair. Confirm a regular login succeeds. Explain why the administrator could
still connect during the incident.

```sh
sql "SELECT application_name, count(*) FROM pg_stat_activity GROUP BY 1"
sql "SHOW max_connections"
sql "SHOW superuser_reserved_connections"
```

## Shell commands

| Command | What it does |
| --- | --- |
| `psql` | Open an interactive session on the primary. Use `\q` to return. |
| `sql "SELECT ..."` | Run one SQL command in a fresh session. |
| `value "SELECT ..."` | Print unformatted query results for shell scripts. |
| `standby "SELECT ..."` | Query the second instance on port 5433 when present. |
| `replica` | Seed a physical standby and wait for streaming. |
| `stop`, `start`, `restart` | Control the primary. |
| `replica_stop`, `replica_start` | Control the second instance. |
| `tail /tmp/server.log` | Inspect primary logs. The second instance logs to `/tmp/standby.log`. |

The primary data directory is `$PGDATA` and the second instance uses
`/tmp/standby`. The client sets a 15-second statement timeout by default.
Checks can run a test query or exercise a script. Lab 89 also restarts the
server to test the preflight script before and after applying a change.

## Suggested DBRE path

| IDs | Area | Start with |
| --- | --- | --- |
| 01–20 | [Performance](01-performance.sh) | 08 for a disk spill, 14 for an invalid index |
| 21–40 | [Replication](02-replication.sh) | 23 for stale reads, 29 for stalled commits, 30 for promotion |
| 41–55 | [Recovery](03-recovery.sh) | 42 for corruption, 49 for an archive failure, 51 for point-in-time recovery |
| 56–65 | [Security](04-security.sh) | 57 for missing schema privileges, 62 for row security |
| 66–75 | [Migrations](05-migrations.sh) | 66 for sequence drift, 67 for constraint validation |
| 76–85 | [Incidents](06-incidents.sh) | 76 for exhaustion, 78 for an idle blocker, 82 for configuration errors |
| 86–90 | [Automation](07-automation.sh) | 86 for failover checks, 89 for configuration preflight |
| 91–100 | [Administration](08-administration.sh) | 91 for configuration, 97 for offline checksums |

For a longer scenario, use the [shared Compose lessons](../README.md) to
practice across restarts. These shorter exercises use real PostgreSQL behavior
with small synthetic datasets. The migration exercises focus on schema and
data compatibility within PostgreSQL 18. The logical replication exercises
cover decoding and publication configuration.

## Verify the catalog

Run `just lab-test 51` for one exercise, `just lab-test 03-recovery` for
a category or `just lab-test all` for all 100. The runner checks that each
initial state fails its check, applies the solution, then verifies the result.
The full suite takes several minutes. Each exercise starts with a fresh cluster
copied from a stopped template inside the disposable container.
