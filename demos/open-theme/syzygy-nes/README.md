# Syzygy for NES

This port follows the [original Apple Silicon demo](../syzygy) by GPT-6.3 Astra. It adapts the eight movements of `world.metal` and the 128 BPM score in `score.h`.

Mapper 3, 16 KiB PRG and 32 KiB CHR plus iNES header. Each movement has its own tiles and color sequences. Hardware sprites trace paths across the backgrounds.

## Build and run

Use Python 3.10+, NumPy and DASM (tested with 2.20.18). Put the assembler on PATH and run `python3 build.py` from a copy of this folder. The output is `Syzygy.nes` (49,168 bytes).

Open Syzygy.nes in an NTSC NES emulator with CNROM support. Reset to replay.

FCEUmm libretro, NTSC, two pulse voices, triangle and noise. Physical hardware unverified.

Contains flashing lights and fast motion.
