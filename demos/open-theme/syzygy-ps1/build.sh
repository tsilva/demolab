#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 generate.py
for src in start.s demo.c; do
  clang --target=mipsel-none-elf -march=mips1 -mabi=32 -msoft-float -mno-abicalls -fno-pic -G0 -ffreestanding -fno-builtin -fno-stack-protector -O2 -mno-check-zero-division -Wall -Wno-unused-command-line-argument -c "$src" -o "$src.o"
done
ld.lld -m elf32ltsmip -T link.ld start.s.o demo.c.o -o demo.elf
llvm-objcopy -O binary demo.elf payload.bin
python3 package.py
