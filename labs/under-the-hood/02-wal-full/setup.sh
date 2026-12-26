#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -n $(docker compose ps -aq) ]]; then
  echo "Use reset.sh to recreate this disposable cluster." >&2
  exit 1
fi

echo "[setup] bringing up primary (300 MiB WAL tmpfs)..."
docker compose up -d

echo "[setup] waiting for primary to report healthy..."
for i in $(seq 1 60); do
  status=$(docker inspect -f '{{.State.Health.Status}}' lab32-primary 2>/dev/null || echo "starting")
  if [ "$status" = "healthy" ]; then
    echo "[setup] lab32-primary is healthy"
    break
  fi
  sleep 3
  if [ "$i" -eq 60 ]; then
    echo "[setup] ERROR: lab32-primary never became healthy, check 'docker logs lab32-primary'"
    exit 1
  fi
done

echo "[setup] creating schema..."
docker exec lab32-primary psql -U postgres -d appdb -c "
  CREATE TABLE IF NOT EXISTS bloatme (id SERIAL PRIMARY KEY, data TEXT);
"

echo "[setup] creating a physical replication slot that nothing will ever consume from..."
docker exec lab32-primary psql -U postgres -c \
  "SELECT pg_create_physical_replication_slot('stuck_slot', true);"

echo "[setup] confirming the slot exists and is inactive:"
docker exec lab32-primary psql -U postgres -c \
  "SELECT slot_name, active, restart_lsn FROM pg_replication_slots;"

bash ./workload.sh
docker exec lab32-primary df -P /pgwal | awk 'NR==2 {exit ($5+0 < 85)}'
