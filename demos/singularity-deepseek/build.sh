#!/bin/zsh
set -e
cd "$(dirname "$0")"
python3 embed.py "$@"
clang -arch arm64 -Os -Wall -Wno-unused-function singularity.c \
  -framework AppKit -framework Metal -framework AudioToolbox -framework CoreGraphics \
  -lz -o singularity -Wl,-dead_strip
ls -l singularity
