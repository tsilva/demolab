#!/bin/zsh
set -eu
cd -- "${0:A:h}"
python3 - <<'PY'
from pathlib import Path
import zlib
shader = Path('intro.metal').read_bytes()
blob = zlib.compress(shader, 9)
Path('shader.h').write_text(
    f'static const unsigned long shader_size={len(shader)};\n'
    'static const unsigned char shader_blob[]={' + ','.join(map(str, blob)) + '};\n'
)
print(f'Metal source: {len(shader)} bytes, embedded: {len(blob)} bytes')
PY
xcrun clang -o qa -DQA -O2 -arch arm64 -fobjc-arc -Wall -Wextra -Wno-unused-parameter \
    main.m score.c stereo.s -framework AppKit -framework Metal -framework MetalKit \
    -framework CoreText -framework AudioToolbox -framework QuartzCore -lz
xcrun clang -o 'Deep Signal' -Oz -arch arm64 -fobjc-arc -Wl,-dead_strip,-x,-no_data_const \
    main.m score.c stereo.s -framework AppKit -framework Metal -framework MetalKit \
    -framework CoreText -framework AudioToolbox -framework QuartzCore -lz
codesign --force --sign - 'Deep Signal'
bytes=$(stat -f '%z' 'Deep Signal')
[[ "$bytes" -le 64000 ]]
printf '%s bytes\n' "$bytes"
