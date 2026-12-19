#!/bin/sh
# Restart KOReader on the Kindle. Waits for the old koreader.sh wrapper to finish
# restoring the Kindle framework before launching again.
. "$(dirname "$0")/_common.sh"
$SSH 'lipc-set-prop com.lab126.powerd wakeUp 1 2>/dev/null
if pgrep -f "[r]eader.lua" >/dev/null; then
  pkill -TERM -f "[r]eader.lua"
  for i in $(seq 1 60); do { pgrep -f "[k]oreader.sh" || pgrep -f "[r]eader.lua"; } >/dev/null || break; sleep 1; done
  sleep 5
fi
lipc-set-prop com.lab126.powerd wakeUp 1 2>/dev/null
cd /mnt/us/koreader && nohup ./koreader.sh > /tmp/kor_launch.log 2>&1 < /dev/null &
sleep 1; echo restarted'
