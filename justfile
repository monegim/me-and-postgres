default:
  @just --list

# Start the primary and wait for it to accept connections
up:
  docker compose up --detach --build --wait postgres

# Start streaming replication for lesson 2
replica-up: up
  docker compose exec -T postgres bash -e < lessons/02-streaming-replication/primary.sh
  docker compose up --detach --wait replica

# Remove both containers and retain their data
down:
  docker compose --profile replication down

status:
  docker compose --profile replication ps

logs service="":
  docker compose --profile replication logs --follow {{service}}

psql service="postgres":
  docker compose exec {{service}} psql -U postgres

# Show connected standbys and their WAL positions
replication:
  docker compose exec -T postgres psql -U postgres -c "SELECT application_name, state, sent_lsn, flush_lsn, replay_lsn, pg_wal_lsn_diff(flush_lsn, replay_lsn) AS pending_bytes FROM pg_stat_replication;"

# Exercise 3: write a probe or check it through the published ports
probe action:
  bash lessons/03-replica-lag/probe.sh {{action}}

# Exercise 3: pause WAL replay on the local standby
lag-start:
  docker compose exec -T replica psql -U postgres -v ON_ERROR_STOP=1 -c "SELECT pg_wal_replay_pause();"

# Exercise 3: resume WAL replay
lag-stop:
  docker compose exec -T replica psql -U postgres -v ON_ERROR_STOP=1 -c "SELECT pg_wal_replay_resume();"

# Exercise 5: create a disposable database and save its backup on the host
backup-lab:
  bash lessons/05-restore/backup.sh

# Exercise 5: restore a backup into a new database and compare with the snapshot
restore-lab directory:
  bash lessons/05-restore/restore.sh {{quote(directory)}}

# List self-contained DBRE exercises
labs:
  bash labs/run.sh list

# Open an isolated lab shell
lab id:
  bash labs/run.sh play {{quote(id)}}

# Run the built-in solution and verify the outcome
lab-test id:
  bash labs/run.sh test {{quote(id)}}

# Start or manage an imported PostgreSQL 16 incident (01–08)
incident id action="setup":
  bash labs/under-the-hood/run.sh {{quote(id)}} {{quote(action)}}

# Rehearse a PostgreSQL 16 to 18 migration
upgrade action="status":
  bash lessons/06-upgrade/upgrade.sh {{quote(action)}}

# Start the Patroni cluster and HAProxy
ha-up:
  docker compose -p dbre-ha -f lessons/07-failover/compose.yaml up -d --build

# Inspect the Patroni cluster from a running node
ha-status node="node1":
  docker compose -p dbre-ha -f lessons/07-failover/compose.yaml exec {{quote(node)}} patronictl -c /etc/patroni.yml list

# Connect through the primary-only HAProxy endpoint
ha-psql:
  PGPASSWORD=postgres PGCONNECT_TIMEOUT=3 psql -X -h 127.0.0.1 -p 5460 -U postgres

# Sample the write endpoint for up to 90 seconds
ha-watch:
  bash lessons/07-failover/watch.sh

# Simulate a crash of the selected lab node
ha-crash node:
  bash lessons/07-failover/node.sh kill {{quote(node)}}

# Rejoin a stopped lab node
ha-rejoin node:
  bash lessons/07-failover/node.sh start {{quote(node)}}

# Delete the HA cluster and its disposable volumes
ha-clean:
  docker compose -p dbre-ha -f lessons/07-failover/compose.yaml down --volumes

# Manage the upgrade target's database-local lock timeout with Ansible
automation mode="check":
  bash lessons/08-automation/run.sh {{quote(mode)}}

# Run an on-call drill (101–105), or use test to exercise the solution
oncall id mode="play":
  bash labs/oncall/run.sh {{quote(id)}} {{quote(mode)}}
