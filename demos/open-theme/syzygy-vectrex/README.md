# Syzygy for Vectrex

This port follows the [original Apple Silicon demo](../syzygy) by GPT-6.3 Astra. It adapts the eight movements of `world.metal` and the 128 BPM score in `score.h`.

Monochrome beam paths and native three-voice music. The recording starts after the console title screen. Brightness, geometry and phosphor persistence vary on real displays.

## Build and run

Use Python 3.10+ and lwasm from LWTOOLS. Put the assembler on PATH and run `python3 build.py` from a copy of this folder. The output is `Syzygy.vec` (32,768 bytes).

Load Syzygy.vec in a Vectrex emulator. Allow the startup screen to finish. Reset to replay.

VecX libretro, monochrome vectors and AY sound. Physical hardware unverified.

Contains flashing lights and fast motion.
