#!/bin/sh
# Authorize the dashboard for Google Tasks (read/write) and Calendar (read-only).
# usage: tools/google-auth.sh ~/Downloads/client_secret_XXXX.json
# The client file is copied to the Kindle; the OAuth flow runs on the Kindle and the
# token is written only there (see docs/google-auth.md). Nothing secret is printed.
set -e
. "$(dirname "$0")/_common.sh"
CLIENT="$1"
[ -f "$CLIENT" ] || { echo "usage: $0 <client_secret_*.json>"; exit 1; }
PORT=53690
KO=/mnt/us/koreader

$SSH "mkdir -p $KO/settings/dashboard && umask 077 && cat > $KO/settings/dashboard/google_client.json && chmod 600 $KO/settings/dashboard/google_client.json" < "$CLIENT"
$SCP "$ROOT/kindle/dashboard.koplugin/tools/oauth_setup.lua" "root@$KINDLE_IP:/tmp/oauth_setup.lua" >/dev/null

echo "Starting authorization on the Kindle (waits up to 10 minutes)..."
ssh -i "$KINDLE_SSH_KEY" -o IdentitiesOnly=yes -o ConnectTimeout=8 -p "$KINDLE_SSH_PORT" \
    -L "$PORT:127.0.0.1:$PORT" "root@$KINDLE_IP" "cd $KO && ./luajit /tmp/oauth_setup.lua; rm -f /tmp/oauth_setup.lua" | while IFS= read -r line; do
  case "$line" in
    "AUTH_URL "*) url="${line#AUTH_URL }"
      echo "請在瀏覽器開啟這個網址，由你本人登入並同意："; echo "$url"
      if [ "$(uname)" = Darwin ]; then open "$url"
      elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$url" >/dev/null 2>&1 || true; fi;;
    *) echo "$line";;
  esac
done
