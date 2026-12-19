#!/bin/sh
# Grab the Kindle framebuffer (8bpp, stride 1088, portrait 1072x1448) and save PNG.
# usage: tools/screenshot.sh [out.png]   (needs .venv with Pillow: python3 -m venv .venv && .venv/bin/pip install pillow)
set -e
. "$(dirname "$0")/_common.sh"
OUT="${1:-$ROOT/cache/screen.png}"; mkdir -p "$(dirname "$OUT")"
RAW="$(mktemp)"
$SSH 'cat /dev/fb0' | head -c $((1088*1448)) > "$RAW"
"$ROOT/.venv/bin/python" - "$RAW" "$OUT" <<'PY'
import sys
from PIL import Image
raw=open(sys.argv[1],'rb').read()
im=Image.frombytes('L',(1088,1448),raw).crop((0,0,1072,1448)).rotate(-90, expand=True)  # dashboard runs rotated clockwise
im.save(sys.argv[2]); print(sys.argv[2])
PY
rm -f "$RAW"
