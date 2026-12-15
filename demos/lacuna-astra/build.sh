#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 - <<'PY'
import pathlib, zlib
data=pathlib.Path('scene.metal').read_bytes()
packed=zlib.compress(data,9)
pathlib.Path('shader.h').write_text('#define SHADER_SIZE %d\nstatic const unsigned char shader[]={%s};\n'%(len(data),','.join(map(str,packed))))
PY
xcrun clang -arch arm64 -mmacosx-version-min=13.0 -Os -fobjc-arc -ffast-math -fno-unwind-tables -fno-asynchronous-unwind-tables -Wl,-dead_strip -Wl,-no_function_starts -Wl,-no_data_const main.m -framework Cocoa -framework Metal -framework MetalKit -framework AudioToolbox -framework QuartzCore -lz -o LACUNA
strip -x LACUNA
codesign --force --sign - LACUNA
python3 - <<'PY'
from pathlib import Path
p=Path('LACUNA'); size=p.stat().st_size
print(f'{p.name}: {size:,} bytes / 64,000 bytes')
if size>64000: raise SystemExit('SIZE LIMIT EXCEEDED')
PY
