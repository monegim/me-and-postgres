set -eu
cd "$(dirname "$0")"
case "$1" in
    check) exec ansible-playbook -i localhost, playbook.yml --check ;;
    apply) exec ansible-playbook -i localhost, playbook.yml ;;
    *) echo "Use check or apply" >&2; exit 2 ;;
esac
