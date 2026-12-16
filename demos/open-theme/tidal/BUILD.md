# TIDAL / Beyond the Surf

A single-file demo for a PAL Amiga 1200. The show runs for 96 bars, or 9,216 vertical blanks. It takes over the display, sound and CPU during playback. Save other work before running it.

## Play

Use a stock PAL A1200 with a 68EC020, AGA and 2 MiB of Chip RAM. Allow at least 574 KB of contiguous free Chip RAM for the program, plus normal OS overhead. No Fast RAM or FPU is required.

Boot the [ADF floppy image](https://demolab.tsilva.eu/downloads/tidal.adf) from DF0: to start the demo automatically. If you built the Hunk yourself, copy `TIDAL` to an Amiga volume in binary mode and run it from AmigaShell. If a transfer removed execute permission, use `Protect TIDAL +e`. Allow a few seconds for procedural setup. Press the left mouse button to return early or let the last scene fade out.

Expect rapid motion, bright palette changes and high-contrast rotating patterns.

## Build

Use Python 3.11 and GNU Binutils targeting m68k-elf. The reference build used Binutils 2.47. Put the cross tools on PATH and run the following command from this directory.

```sh
python3 build.py
```

The build includes all the generated data in this folder. It invokes the assembler, linker, objcopy and nm with a default prefix of `m68k-elf-`. Set `CROSS` to override that prefix. It emits one AmigaDOS Hunk executable named `TIDAL` and checks the 65,536-byte limit. The intermediates are `show.o`, `show.elf` and `show.raw`.

To regenerate the data first, use Python with Pillow and NumPy. The reference versions were Pillow 10.0.1 and NumPy 1.26.4.

```sh
python3 art.py
python3 colors.py
python3 music.py
python3 shapes.py
python3 build.py
```

### How it fits

* `show.s` handles startup, takeover, restoration, the timeline, palette fades and Copper lists. The loader reserves a single Chip RAM hunk of 573,208 bytes including the code, data and working space. The on-disk executable is 61,248 bytes.
* `art.py` draws original indexed illustrations and a spiral field. It packs five bitplanes with row deltas and backreferences. The 68020 expands the data at launch. A sixth bitplane carries moving dots and the blitter clears it in the background.
* `dots.s` transforms a trefoil and torus, plots waves, and animates rain, stars and sparks. `plasma.s` builds a radial field on the Amiga and scrolls the two groups of planes independently. `tiles.s` builds stripes and emits new bitplane pointers and scroll values for each raster line.
* `player.s` drives Paula directly. The four lanes play percussion, bass, chord loops and lead. `music.py` synthesizes the signed samples and builds the tracker score. A row lasts six vertical blanks. Each of the 12 parts lasts eight bars.

## Check the build

The reference test used the [PUAE libretro core](https://docs.libretro.com/library/puae/) on Apple silicon with the built-in AROS ROM. Use a C compiler and a compatible PUAE dynamic library. Neither an emulator nor a ROM is included. Run after building.

```sh
python3 test.py /path/to/puae_libretro.dylib
```

The harness sets up a temporary Amiga volume, boots its startup sequence, sends a left mouse click during one run and plays the entire show in a second run. It checks the emulator log, the counter at vertical blank, motion samples in each part, and the peak stereo PCM amplitude. It saves logs, traces, raw 44.1 kHz stereo signed 16-bit audio and final PPM images in this directory. Open the two final images to confirm the shell printed `TIDAL EXITED`. The timing checks assume the reference core configuration and boot speed.

The reference run used a 24-bit 68020, AGA, PAL, 2 MiB of Chip RAM, no Fast RAM, no FPU, no JIT and cycle-exact options. The emulator identifies its 68020 timing as approximate. The counter advanced once per emulated frame from the first observed active tick through 9,215. The program completed 9,216 ticks. Both exit paths returned to the AROS shell. No DMA restart warning or illegal instruction appeared in the log. This is an emulator test with sampled images and audio checks. It does not instrument every memory access. Physical hardware and Commodore Kickstart 3.0 and 3.1 remain untested.

The companion MP4 uses the active 288 by 192 area from emulated video, enlarged three times with nearest-neighbor scaling. It plays at 50 frames per second with captured stereo audio resampled to match. The video contains no replacement artwork or external music.

Reference SHA-256 for the executable

```
72493de2524181ddd33417c5ca7fbe9e319642f7ee0a188b2199fb0d17120424
```
