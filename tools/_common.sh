# shellcheck shell=sh
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/config.sh" ] || { echo "missing config.sh (copy config.example.sh)"; exit 1; }
. "$ROOT/config.sh"
SSH="ssh -i $KINDLE_SSH_KEY -o IdentitiesOnly=yes -o ConnectTimeout=8 -p $KINDLE_SSH_PORT root@$KINDLE_IP"
SCP="scp -i $KINDLE_SSH_KEY -o IdentitiesOnly=yes -o ConnectTimeout=8 -P $KINDLE_SSH_PORT"
