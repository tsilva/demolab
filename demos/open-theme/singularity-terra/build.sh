#!/bin/sh
set -eu
python3 - <<'END'
from pathlib import Path
import json
lines = Path('shader.metal').read_text().splitlines(keepends=True)
Path('shader.h').write_text('static const char *shaderSource =\n' + '\n'.join(map(json.dumps, lines)) + ';\n')
END
clang -Os -arch arm64 -fobjc-arc -framework Cocoa -framework Metal -framework MetalKit -framework AudioToolbox -framework QuartzCore main.m -o SINGULARITY
strip -x SINGULARITY
