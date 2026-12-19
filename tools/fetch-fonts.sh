#!/bin/sh
# Download Noto Sans TC (SIL Open Font License) into the plugin's fonts/ folder.
set -e
cd "$(dirname "$0")/../kindle/dashboard.koplugin/fonts"
for w in Bold Black; do
  [ -s "NotoSansTC-$w.otf" ] || curl -fsSL -o "NotoSansTC-$w.otf" \
    "https://github.com/notofonts/noto-cjk/raw/main/Sans/SubsetOTF/TC/NotoSansTC-$w.otf"
done
ls -la
