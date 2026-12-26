set -eu
case "$2" in
    node1|node2) ;;
    *) echo "Choose node1 or node2" >&2; exit 2 ;;
esac
docker compose -p dbre-ha -f lessons/07-failover/compose.yaml "$1" "$2"
