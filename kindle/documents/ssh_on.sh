#!/bin/sh
# Start KOReader's dropbear as a standalone SSH server (key-only, port 2222). Log: /mnt/us/ssh_log.txt
OUT=/mnt/us/ssh_log.txt
run() {
  cd /mnt/us/koreader || exit 1
  echo "== id"; id
  if [ -f /tmp/dropbear_koreader.pid ] && kill -0 "$(cat /tmp/dropbear_koreader.pid)" 2>/dev/null; then
    echo "already running"
  else
    iptables -C INPUT -p tcp --dport 2222 -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT 2>/dev/null || \
      iptables -A INPUT -p tcp --dport 2222 -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT
    iptables -C OUTPUT -p tcp --sport 2222 -m conntrack --ctstate ESTABLISHED -j ACCEPT 2>/dev/null || \
      iptables -A OUTPUT -p tcp --sport 2222 -m conntrack --ctstate ESTABLISHED -j ACCEPT
    ./dropbear -E -R -s -p 2222 -P /tmp/dropbear_koreader.pid
    sleep 2
  fi
  echo "== pid"; cat /tmp/dropbear_koreader.pid 2>&1
  echo "== ip"; ifconfig wlan0 2>&1 | grep 'inet '
  echo "== listen"; netstat -tln 2>/dev/null | grep 2222
}
if [ "$(id -u)" = "0" ]; then run > "$OUT" 2>&1; else /var/local/kmc/bin/su -c "sh /mnt/us/documents/ssh_on.sh" ; exit; fi
grep -A1 '== ip' "$OUT"
