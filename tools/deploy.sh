#!/bin/sh
# Copy dashboard.koplugin (incl. fonts) to the Kindle's KOReader plugins folder.
set -e
. "$(dirname "$0")/_common.sh"
P="$ROOT/kindle/dashboard.koplugin"
[ -s "$P/fonts/NotoSansTC-Black.otf" ] || sh "$ROOT/tools/fetch-fonts.sh"
$SSH 'mkdir -p /mnt/us/koreader/plugins/dashboard.koplugin /mnt/us/koreader/fonts/dashboard'
# fonts go to KOReader's font dir (Font:getFace resolves names relative to ./fonts); copy only when missing
if ! $SSH 'test -s /mnt/us/koreader/fonts/dashboard/NotoSansTC-Black.otf'; then
  (cd "$P/fonts" && COPYFILE_DISABLE=1 tar cf - *.otf) | $SSH 'tar xf - -C /mnt/us/koreader/fonts/dashboard'
fi
# extract to a new folder, then swap: files removed or moved in the repo do not linger on the Kindle
(cd "$P" && COPYFILE_DISABLE=1 tar cf - --exclude=fonts --exclude=spec --exclude='._*' --exclude='.DS_Store' .) | \
  $SSH 'cd /mnt/us/koreader/plugins && rm -rf dashboard.koplugin.new && mkdir dashboard.koplugin.new &&
        tar xf - -C dashboard.koplugin.new && rm -rf dashboard.koplugin && mv dashboard.koplugin.new dashboard.koplugin'
echo "deployed to $KINDLE_IP"

# First-time weather setup (interactive only): if weather_config.json is missing on the Kindle,
# run weather-setup.sh so deployment and CWA/Wi-Fi setup happen in one step.
if [ -t 0 ] && ! $SSH 'test -s /mnt/us/koreader/settings/dashboard/weather_config.json'; then
  echo "Kindle 尚未設定 weather_config.json，進入互動設定（直接按 Enter 可略過）："
  sh "$ROOT/tools/weather-setup.sh"
fi
