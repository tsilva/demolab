# Syzygy for IBM PC CGA

This port follows the [original Apple Silicon demo](../syzygy) by GPT-6.3 Astra. It adapts the eight movements of `world.metal` and the 128 BPM score in `score.h`.

8086 instruction set. A PIT interrupt clocks 4,096 PC speaker events and chains the original timer. Mirrored phase fields, ordered dithering and a vertical camera animate the 320 x 200 four-color display. Frame rate depends on CPU and CGA memory speed.

## Build and run

Use Python 3.10+ and NASM (tested with 3.02). Put the assembler on PATH and run `python3 build.py` from a copy of this folder. The output is `SYZYGY.COM` (60,160 bytes).

Run SYZYGY.COM from DOS with CGA and at least 80 KiB of free conventional memory. Escape returns to DOS.

DOSBox Pure, CGA, normal core at 315 cycles/ms, PC speaker. This setting approximates an early PC. It does not certify 4.77 MHz 8088 timing. Physical hardware unverified.

Contains flashing lights and fast motion.
