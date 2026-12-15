#!/bin/zsh
set -eu
cd -- "${0:A:h}"
python3 - <<'PY'
from pathlib import Path
import zlib
source = Path("river.metal").read_bytes()
data = zlib.compress(source,9)
Path("shader.h").write_text(
    f"enum {{ shaderSize={len(source)} }};\n"
    "static const unsigned char shaderBytes[]={\n"
    + "\n".join(",".join(str(b) for b in data[i:i+24])+"," for i in range(0,len(data),24))
    + "\n};\n"
)
PY
xcrun clang -arch arm64 -std=gnu11 -mmacosx-version-min=14.0 -Oz -fno-unwind-tables \
  -flto -fobjc-arc -Wl,-dead_strip -Wl,-rename_section,__TEXT,__const,__DATA,__const -Wl,-x -Wl,-no_data_const \
  main.m score.c master.s -framework AppKit -framework Metal -framework MetalKit \
  -framework AudioToolbox -framework CoreAudio -framework QuartzCore -lz "$@"
