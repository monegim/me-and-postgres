#!/usr/bin/env bash
set -euo pipefail
echo "[setup] filling the WAL filesystem to at least 85%..."
docker exec lab32-primary bash -ec '
  for i in $(seq 1 60); do
    psql -U postgres -d appdb -v ON_ERROR_STOP=1 -c "INSERT INTO bloatme (data) SELECT repeat(chr(65+(random()*25)::int),1000) FROM generate_series(1,8000);"
    psql -U postgres -d appdb -v ON_ERROR_STOP=1 -c "DELETE FROM bloatme;"
    used=$(df -P /pgwal | tail -1 | tr -s " " | cut -d" " -f5 | tr -d "%")
    if [ "$used" -ge 85 ]; then
      df -h /pgwal
      exit 0
    fi
  done
  echo "The workload finished below the incident threshold."
  df -h /pgwal
'
