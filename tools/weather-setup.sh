#!/bin/sh
# Interactive setup for /mnt/us/koreader/settings/dashboard/weather_config.json on the Kindle.
# Stores CWA API key, Wi-Fi SSID -> district mapping, and favorite districts directly on the Kindle
# (never written to the git repository). Safe to re-run at a second Wi-Fi to add another SSID.
set -eu
. "$(dirname "$0")/_common.sh"

REMOTE_DIR="/mnt/us/koreader/settings/dashboard"
REMOTE_FILE="$REMOTE_DIR/weather_config.json"

echo "已連線 Kindle：$KINDLE_IP"

CUR_SSID=$($SSH '/usr/bin/wpa_cli -i wlan0 status 2>/dev/null | sed -n "s/^ssid=//p" | head -n 1' || true)
EXISTING=$($SSH "cat '$REMOTE_FILE' 2>/dev/null || true")

TMP_JSON=$(mktemp)
trap 'rm -f "$TMP_JSON"' EXIT

CUR_SSID="$CUR_SSID" EXISTING="$EXISTING" python3 - "$TMP_JSON" <<'PY'
import json, os, sys

tty = open("/dev/tty", "r", encoding="utf-8")
def ask(prompt):
    sys.stdout.write(prompt)
    sys.stdout.flush()
    line = tty.readline()
    if line == "":
        raise KeyboardInterrupt()
    return line.strip()

out_path = sys.argv[1]
cur_ssid = os.environ.get("CUR_SSID", "").strip()
existing_raw = os.environ.get("EXISTING", "").strip()

cfg = {}
if existing_raw:
    try:
        cfg = json.loads(existing_raw)
    except Exception:
        cfg = {}

if not isinstance(cfg, dict):
    cfg = {}

PRESETS = [
    {"city": "台北", "district": "內湖區", "lat": 25.0697, "lon": 121.5889},
    {"city": "台中", "district": "西屯區", "lat": 24.1813, "lon": 120.6462},
]

# 1. CWA API Key
old_key = cfg.get("cwa_api_key") or ""
if old_key:
    masked = old_key[:8] + "..." + old_key[-4:] if len(old_key) > 12 else "***"
    ans = ask(f"中央氣象署 CWA 授權碼（留空沿用 {masked}，輸入 - 清除）：")
    if ans == "-":
        cfg.pop("cwa_api_key", None)
    elif ans:
        cfg["cwa_api_key"] = ans
else:
    ans = ask("中央氣象署 CWA 授權碼（CWA-...，留空則使用 Open-Meteo）：")
    if ans:
        cfg["cwa_api_key"] = ans

# 2. Wi-Fi SSID -> district mapping
wifi = cfg.get("wifi_locations")
if not isinstance(wifi, dict):
    wifi = {}

if cur_ssid:
    cur_map = wifi.get(cur_ssid)
    cur_desc = f"目前對應：{cur_map.get('city','')} {cur_map.get('district','')}" if isinstance(cur_map, dict) else "尚未對應"
    print(f"\n偵測到 Kindle 目前連線的 Wi-Fi：{cur_ssid}（{cur_desc}）")
    print("  1) 台北 內湖區")
    print("  2) 台中 西屯區")
    print("  3) 自訂縣市與區")
    print("  4) 略過（保留原設定）")
    ch = ask("請選擇這個 Wi-Fi 對應的地點 [1-4，預設 4]：")
    if ch == "1":
        wifi[cur_ssid] = dict(PRESETS[0])
    elif ch == "2":
        wifi[cur_ssid] = dict(PRESETS[1])
    elif ch == "3":
        city = ask("  縣市（例如 台北、新北、台中）：")
        dist = ask("  區／鄉鎮（例如 大安區、板橋區）：")
        lat = ask("  緯度（選填，直接按 Enter 略過）：")
        lon = ask("  經度（選填，直接按 Enter 略過）：")
        if city and dist:
            entry = {"city": city, "district": dist}
            if lat and lon:
                entry["lat"] = float(lat)
                entry["lon"] = float(lon)
            wifi[cur_ssid] = entry
else:
    print("\n未偵測到目前 Wi-Fi SSID，略過 Wi-Fi 綁定。")

cfg["wifi_locations"] = wifi

# 3. Favorites & default_location
if not isinstance(cfg.get("favorites"), list) or len(cfg["favorites"]) == 0:
    cfg["favorites"] = [dict(p) for p in PRESETS]
if not isinstance(cfg.get("default_location"), dict):
    cfg["default_location"] = dict(cfg["favorites"][0])

with open(out_path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")

print(f"\n已準備寫入設定（Wi-Fi 對應 {len(wifi)} 組，最愛 {len(cfg['favorites'])} 組，CWA：{'已設定' if cfg.get('cwa_api_key') else '未設定'}）")
PY

$SSH "mkdir -p '$REMOTE_DIR'"
$SCP "$TMP_JSON" "root@$KINDLE_IP:$REMOTE_FILE.tmp" >/dev/null
$SSH "chmod 600 '$REMOTE_FILE.tmp' && mv '$REMOTE_FILE.tmp' '$REMOTE_FILE'"
echo "已寫入 Kindle：$REMOTE_FILE"

echo "正在實機測試抓取 CWA 天氣..."
$SSH 'cd /mnt/us/koreader && LD_LIBRARY_PATH=./libs ./luajit -e "
package.path = \"plugins/dashboard.koplugin/?.lua;common/?.lua;frontend/?.lua;./?.lua\"
package.cpath = \"common/?.so;libs/?.so;./?.so\"
local rj = require(\"rapidjson\")
local http = require(\"socket.http\")
local ltn12 = require(\"ltn12\")
local cwa = require(\"dashboard/cwa\")
local f = io.open(\"/mnt/us/koreader/settings/dashboard/weather_config.json\")
local cfg = f and rj.decode(f:read(\"*a\")) or {}
if f then f:close() end
if not cfg.cwa_api_key or cfg.cwa_api_key == \"\" then
    print(\"（未填 CWA 授權碼，將使用 Open-Meteo 免費預報）\")
    os.exit(0)
end
local loc = (cfg.favorites and cfg.favorites[1]) or { city = \"台北\", district = \"內湖區\" }
local function get_json(url)
    local t = {}
    local ok, code = http.request{ url = url, sink = ltn12.sink.table(t) }
    if not ok or code ~= 200 then return nil, code end
    return rj.decode(table.concat(t))
end
local j7, e7 = get_json(cwa.url_7d(loc.city, loc.district, cfg.cwa_api_key))
local j3 = get_json(cwa.url_3d(loc.city, loc.district, cfg.cwa_api_key))
local p, pe = j7 and cwa.parse(j3, j7, os.date(\"*t\"), loc.district) or nil, e7
if p then
    print(string.format(\"✓ CWA 測試成功！%s・%s 現溫 %s°，體感 %s°，預報 %d 天\",
        tostring(loc.city), tostring(loc.district), tostring(p.temp), tostring(p.feels), #(p.days or {})))
else
    print(\"✗ CWA 測試失敗：\", tostring(pe))
    os.exit(1)
end
"'
