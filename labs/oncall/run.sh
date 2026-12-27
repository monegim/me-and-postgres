#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
unset COMPOSE_FILE COMPOSE_PROJECT_NAME
id=$1
mode=${2:-play}
case "$mode" in
    play|test) ;;
    *) echo 'Use play or test.' >&2; exit 2 ;;
esac
case "$id" in
    101)
        compose=(docker compose -p dbre-slow -f slow.yaml)
        ;;
    102|103|104)
        exec bash ../run.sh "$mode" "$id"
        ;;
    105)
        compose=(docker compose -p dbre-retry -f ../../lessons/07-failover/compose.yaml -f retry.yaml)
        ;;
    *) echo 'Choose an on-call lab from 101 to 105.' >&2; exit 2 ;;
esac
if [[ -n $("${compose[@]}" ps -aq) ]]; then
    echo "This lab already has containers. Inspect them before restarting." >&2
    exit 1
fi
trap '"${compose[@]}" down --volumes --remove-orphans' EXIT
if [[ $id == 101 ]]; then
    "${compose[@]}" up -d --wait --wait-timeout 60
    if [[ $mode == test ]]; then
        for fault in lock pool plan; do
            "${compose[@]}" exec -T -u postgres db bash /lab/slow.sh test "$fault"
            "${compose[@]}" down --volumes
            if [[ $fault != plan ]]; then "${compose[@]}" up -d --wait --wait-timeout 60; fi
        done
    else
        "${compose[@]}" exec -u postgres db bash /lab/slow.sh play
    fi
else
    "${compose[@]}" up -d --build
    bash retry.sh "$mode"
fi
