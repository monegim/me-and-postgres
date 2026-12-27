#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"

if [[ ${1:-} == list ]]; then
    for file in [0-9]*.sh; do
        echo "${file%.sh}"
        awk -F '"' '/^exercise / {print "  " $2 "  " $4}' "$file"
    done
    exit
fi

mode=${1:-}
id=${2:-}
case "$mode" in
    play) options=-it ;;
    test) options= ;;
    *) exit 2 ;;
esac
[[ $id =~ ^([0-9]{2}|10[0-4])$ || ($mode == test && ( $id == all || $id =~ ^[0-9]{2}-[a-z]+$ )) ]] || exit 2
files=()
for file in [0-9]*.sh oncall/replication.sh; do
    if [[ $file == oncall/* && $id == all ]]; then continue; fi
    if [[ $id == all || $id.sh == "$file" ]] || grep -q "^exercise \"$id\" " "$file"; then
        files+=("$file")
    fi
done
if [[ ${#files[@]} == 0 ]]; then
    echo "Unknown lab. Run just labs." >&2
    exit 2
fi

if [[ $id == *-* ]]; then id=all; fi

docker run --rm $options --network none --user postgres \
    --memory 768m --cpus 2 --pids-limit 120 --entrypoint bash postgres:18 \
    -ec "$(cat environment.sh "${files[@]}")" lab "$mode" "$id"
