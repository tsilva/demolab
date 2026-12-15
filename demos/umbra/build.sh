#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 - <<'PY'
from pathlib import Path
import zlib
b=Path("umbra.metal").read_bytes()
Path("visual.inc").write_text("#define SHADER_SIZE %d\nstatic const unsigned char visual[]={%s};\n"%(len(b),",".join(map(str,zlib.compress(b,9)))))
PY
xcrun clang -Os -arch arm64 -mmacosx-version-min=13.0 -fobjc-arc -ffp-contract=fast -framework Cocoa -framework Metal -framework MetalKit -framework QuartzCore -framework AVFAudio -lz -Wl,-dead_strip,-no_data_const -Wno-deprecated-declarations intro.m score.c master.s -o Umbra
strip -x Umbra
codesign -f -s - Umbra
test "$(stat -f %z Umbra)" -le 64000
