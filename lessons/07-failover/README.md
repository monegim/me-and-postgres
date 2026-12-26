# Lesson 7 — Failover through a write endpoint

Use Docker Compose, just and a host `psql` client. The first run builds
Patroni and downloads etcd and HAProxy. This lab has two database nodes
and a single etcd server. Losing that coordination service is a separate
failure mode. Replication is asynchronous.

## 1. Baseline

Run `just ha-up`. Repeat `just ha-status` until the leader is running and
the replica is streaming with no lag. Record node names and timeline.
Run `just ha-psql` to connect through HAProxy on localhost port 5460.

```sql
SELECT inet_server_addr(), pg_is_in_recovery();
CREATE TABLE ha_marker(id integer PRIMARY KEY);
INSERT INTO ha_marker VALUES (1);
SELECT state, replay_lsn >= pg_current_wal_lsn() AS caught_up FROM pg_stat_replication;
```

Repeat the last query until the standby is caught up. Stop the drill if it
is missing or behind. The marker is your recovery checkpoint. Exit with `\q`.

## 2. Crash the leader

In one terminal run `just ha-watch` and confirm successful probes. In a second
terminal run `just ha-crash node1` **only if node1 is the leader**. Substitute
node2 if it leads. This forcibly stops the selected lab container.

Use `just ha-status node2` from the surviving node. Measure the interval
from the first failed probe to the first successful probe on the new address.
A fresh connection is required. Existing connections are interrupted.

## 3. Verify and rejoin

Connect with `just ha-psql` again. Confirm the marker survived, the server
is writable, and a new write succeeds.

```sql
SELECT inet_server_addr(), pg_is_in_recovery(), id FROM ha_marker;
INSERT INTO ha_marker VALUES (2);
```

Run `just ha-rejoin node1` with the stopped node's name. Verify streaming
on the new timeline and check that HAProxy still routes to the new leader.
If rejoin fails, inspect `docker compose -f lessons/07-failover/compose.yaml logs --tail 50`
before considering a rebuild. A missing marker means data loss in this
exercise. Record it before resetting the lab.

Use `just ha-clean` to delete these disposable volumes. For a repeatable
test, start again with a fresh cluster.

[Patroni health endpoints](https://patroni.readthedocs.io/en/latest/rest_api.html)
