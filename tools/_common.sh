# shellcheck shell=sh
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/config.sh" ] || { echo "missing config.sh (copy config.example.sh)"; exit 1; }
_ENV_KINDLE_IP="${KINDLE_IP:-}"
. "$ROOT/config.sh"
[ -n "$_ENV_KINDLE_IP" ] && KINDLE_IP="$_ENV_KINDLE_IP"
KINDLE_SSH_PORT="${KINDLE_SSH_PORT:-2222}"

if [ -z "$KINDLE_IP" ] || [ "$KINDLE_IP" = "auto" ] || [ "$KINDLE_IP" = "<KINDLE_IP>" ]; then
    KINDLE_IP=$(python3 - "$KINDLE_SSH_PORT" <<'PY'
import concurrent.futures, re, socket, subprocess, sys
port = int(sys.argv[1])
out = subprocess.check_output(["ifconfig"]).decode(errors="ignore")
subnets = sorted(set(re.findall(r"inet (\d+\.\d+\.\d+)\.\d+ netmask 0xffffff00", out)))
def check(ip):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(0.35)
    try:
        return ip if s.connect_ex((ip, port)) == 0 else None
    except Exception:
        return None
    finally:
        s.close()
found = []
for sub in subnets:
    with concurrent.futures.ThreadPoolExecutor(max_workers=64) as ex:
        found.extend([r for r in ex.map(check, [f"{sub}.{i}" for i in range(1, 255)]) if r])
if found:
    print(found[0])
PY
    )
    if [ -z "$KINDLE_IP" ]; then
        echo "Kindle not found on local subnet (port $KINDLE_SSH_PORT). Set KINDLE_IP=... to override." >&2
        exit 1
    fi
fi

SSH="ssh -i $KINDLE_SSH_KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=8 -p $KINDLE_SSH_PORT root@$KINDLE_IP"
SCP="scp -i $KINDLE_SSH_KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=8 -P $KINDLE_SSH_PORT"
