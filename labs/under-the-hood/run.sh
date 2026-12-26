#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
id=${1:-}
action=${2:-setup}
if [[ ! $id =~ ^0[1-8]$ ]]; then
    echo "Choose an incident ID from 01 through 08." >&2
    exit 2
fi
cd "$id"-*
unset COMPOSE_FILE COMPOSE_PROJECT_NAME
case "$action" in
    setup)
        if [[ -n $(docker compose ps -aq) ]]; then
            echo "Incident $id already exists. Use status or reset." >&2
            exit 1
        fi
        exec ./setup.sh
        ;;
    check|reset) exec "./$action.sh" ;;
    status) exec docker compose ps -a ;;
    logs) exec docker compose logs --tail 100 ;;
    clean) exec docker compose down --volumes ;;
    *) echo "Use setup, check, status, logs, reset or clean." >&2; exit 2 ;;
esac
