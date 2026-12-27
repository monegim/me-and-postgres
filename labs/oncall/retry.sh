#!/usr/bin/env bash
set -euo pipefail
compose=(docker compose -p dbre-retry -f ../../lessons/07-failover/compose.yaml -f retry.yaml)
client() { "${compose[@]}" exec -T client python /tmp/client.py "$@"; }
"${compose[@]}" cp client.py client:/tmp/client.py
"${compose[@]}" cp retry-shell.sh client:/tmp/retry-shell.sh
client setup
client submit &
pid=$!
# Fence the old leader only after the transaction is visible on the replica.
leader=$(client ready)
"${compose[@]}" kill "$leader"
wait "$pid"
if [[ $1 == test ]]; then
    "${compose[@]}" exec -T client bash /tmp/retry-shell.sh test
else
    "${compose[@]}" exec client bash --rcfile /tmp/retry-shell.sh -i
fi
