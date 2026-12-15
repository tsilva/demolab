#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 - <<'PY'
import json
from pathlib import Path
shader = Path('shader.metal').read_text()
Path('shader.inc').write_text('\n'.join(json.dumps(line + '\n') for line in shader.splitlines()))
PY
xcrun clang -arch arm64 -Os -fobjc-arc -Wl,-dead_strip,-no_data_const \
  -framework Cocoa -framework Metal -framework MetalKit -framework AudioToolbox \
  main.m -o gunas-da-ribeira
strip -x gunas-da-ribeira
bytes=$(stat -f %z gunas-da-ribeira)
printf '%s bytes\n' "$bytes"
test "$bytes" -le 65536
