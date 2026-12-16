# SYZYGY for PlayStation

A two-minute PlayStation interpretation of the original GPT-6.3 Astra [Apple silicon Syzygy](https://demolab.tsilva.eu/syzygy/apple-silicon). The reference for the effects and music is [world.metal and score.h](https://github.com/tsilva/demolab/tree/main/demos/open-theme/syzygy).

## Build

Use an LLVM toolchain with the little-endian MIPS target and Python 3.10 or newer. Put clang, ld.lld, llvm-objcopy and python3 on PATH. The tested toolchain is LLVM 23.1.7. No SDK, external art, samples or firmware are used.

Run `sh build.sh`. This produces Syzygy.exe and a standalone disc pair, Syzygy.cue and Syzygy.bin. The generated tables.h, payload.bin, demo.elf and object files can be removed after building.

To make a single-file disc image, run `chdman createcd -i Syzygy.cue -o Syzygy.chd` from the build directory.

## Run

Open the [CHD disc image](https://demolab.tsilva.eu/downloads/syzygy-ps1.chd) in PCSX-ReARMed. For emulators that use BIN/CUE or PS-X EXE, extract the [compatibility ZIP](https://demolab.tsilva.eu/downloads/syzygy-ps1.zip) and open Syzygy.exe or Syzygy.cue. Keep Syzygy.bin beside the CUE. Use NTSC at normal speed and a 4:3 viewport. Flashing effects and rapid cuts occur. The disc is a homebrew image without retail authentication. Verified with PCSX-ReARMed using its HLE BIOS. Physical hardware remains untested.

## Approach

* start.s and link.ld set up a freestanding MIPS I program at 0x80010000. demo.c drives two video buffers and advances the music on the same clock as the graphics. The words at 0x8000ff00 report frame, movement, score row and a signature for emulator checks.
* scene.h redraws the original Metal effects as fixed-point polygon geometry, Gouraud gradients and additive light. end.h sequences the eight 900-frame movements, including the eight beat cuts inside the crystal movement. The imagery and synthesis are approximations.
* generate.py creates the sine table, tuning table and SPU ADPCM instruments. music.h schedules the original harmony, arpeggios, melody, drum breaks and delayed notes for hardware mixing. No prerecorded soundtrack is needed.
* package.py writes the PS-X EXE header, ISO 9660 directory and Mode 2 Form 1 sectors with error detection and parity. The 64 KiB budget applies to the standalone executable, including its header and padding.
