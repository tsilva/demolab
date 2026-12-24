# RIFT for the Amiga 1200

A 43-second flight from a black hole through a twisting light shaft, a chrome braid, a rotating particle knot and a mechanical flower. The music and visuals run from one AmigaDOS executable. The silent edition has the same visual sequence.

## Play

Boot `RIFT64.adf` in DF0 on a PAL Amiga 1200 with AGA, a 68EC020 and 2 MiB Chip RAM. The startup sequence launches the program. Allow about 67 seconds from reset on the reference emulator while the 68020 reconstructs the artwork and music. The original `RIFT.adf` starts in about 36 seconds and has higher fidelity audio. Use `RIFT-Silent.adf` for silent playback.

From AmigaShell, run `RIFT64`, `RIFT` or `RIFT-Silent` directly. Transfer the binary intact and use `Protect RIFT64 +e` if execute permission is missing. Save your work first. During playback the demo takes over the display and suspends normal multitasking. Both music editions also use Paula. Press the left mouse button to leave early or let the final scene fade out. Expect high contrast, rapid motion and quick cuts.

## Build from a working copy

Use Python 3.11 or later and GNU Binutils targeting m68k-elf. The reference build used Binutils 2.47. Put the cross tools on PATH or set `CROSS` to an alternative prefix. Building a disk also needs `xdftool` from amitools. The commands below replace the named build products in the working directory.

```sh
python3 build.py --compact --disk
python3 build.py --disk
python3 build.py --silent --disk
```

Omit `--disk` for the standalone executable. Each ADF is an 880 KiB DOS0 floppy. Filesystem timestamps can change its hash. To verify the executable in a disk image, extract it with `xdftool RIFT64.adf read RIFT64` in a separate directory and compare it with the original.

| Reference file | Bytes | SHA-256 |
| --- | ---: | --- |
| RIFT64 | 63,668 | `d76755d1e8e86845f2bbd27e72f6a218425951d35b913d2cbe2772102bb1d80c` |
| RIFT64.adf | 901,120 | `dcd95d48f25f6a8ceeea5f14edb8af60e0c561137518909c00e4d0a233406173` |
| RIFT | 319,148 | `cd3feeec2c8f2e127aca9e7deb1490d7533de4efb47ead11e3b880988a4d742a` |
| RIFT.adf | 901,120 | `4fd7f31d54d1fb6f312ac15014db00650938a736823a6847f0b60bd25f154869` |
| RIFT-Silent | 115,084 | `5f0a5ecb3794222f1227ba7508e8b5c701921e8fa239477b2999020b58e5c586` |
| RIFT-Silent.adf | 901,120 | `9ccfea32534bd35888c91d2be90be03753ff7d638c0c564ab5a1d58045f5f6f5` |

## Fitting RIFT64 below 64,000 bytes

The single executable includes the AmigaDOS header and relocations. The disk also carries the filesystem, boot block, startup script and unused space. No other file supplies graphics, code or sound.

| Contents | Bytes |
| --- | ---: |
| Music stream, amplitude table and drum detail | 30,715 |
| Three compressed paintings | 23,207 |
| Palette stops, braid background and rounding corrections | 1,272 |
| Code, remaining tables, alignment and Hunk metadata | 8,474 |
| Total | 63,668 |

The 68020 renders the tunnel and flower together in fixed point and renders one third of the braid. A 423-byte table corrects 139 rounding differences before symmetry fills the other samples. The other three fields use an edge predictor and adaptive binary range coding. Startup transposes all six into bitplanes. The player then uses the original cuts, scroll routines, palette animation, sprites and particles.

The compact build reserves 1,023,900 bytes across two Chip RAM blocks. The painting decoder borrows the destination bitplanes until transposition begins. The indexed image buffer then becomes space for the music decoder, PCM, Copper lists and particle trails.

The original Sound recording was downmixed and compressed with a sparse modified discrete cosine transform. The encoder retained 23,300 coefficients. Short vectors sampled from the recording encode high-frequency percussion detail in 8 ms blocks. Paula plays the resulting mono signal on both channels at about 8 kHz. The arrangement and duration are intact, but the sound loses high frequencies and some transient detail. All seven compact assets are included in `compact/`. Building the executable requires no original WAV or external asset downloads.

## Inside the illusion

* The active display is 288 by 176 with eight AGA bitplanes. A double-buffered Copper list sets fine scroll and the distance to the next source row for every scanline. This lets the braid spin, reverse and fold without copying a screen. Most pixels encode one of four materials and a position on a 64-color light ramp. Palette rotation moves the lights.
* Six indexed fields expand into Chip RAM at startup. In the original and silent builds the tunnel and flower each store just over half their pixels. The braid stores 69 cross-sections and reconstructs the other two thirds by rotating material indices. The 68020 decodes byte deltas with rANS and transposes the results into bitplanes. The original build reserves 943,624 bytes of contiguous Chip RAM and the silent build reserves 739,608 bytes.
* The opening uses eight multiplexed hardware sprites. The knot projects 300 points using fixed-point rotations and perspective. The blitter clears a fifth plane while four consecutive particle exposures share the display with a four-plane nebula.
* The original instrumental soundtrack was generated with OpenAI Sound. In the original edition the packaged asset `pulse.bin` contains a trimmed, downmixed, resampled version encoded with three-bit adaptive deltas. The 68020 decodes ahead into a 64 KiB ring. Paula plays the same samples on the left and right at about 12.5 kHz. The silent build omits the stream, decoder and step table.
* The build includes the compiled artwork. To regenerate the original edition’s `inks.bin` and `light.bin` and write six diagnostic PNGs, run `python3 art.py` before building. The reference versions were NumPy 1.26.4, SciPy 1.17.1 and Pillow 10.0.1. The assembly startup, Hunk writer and PUAE harness adapt DemoLab's existing Amiga scaffolding.

## Check the floppy

A C compiler and a compatible PUAE libretro library are required. No emulator or ROM is included. Work on a copy because the core can change disk permissions. The reference test used the built-in AROS ROM, PAL A1200OG, a 24-bit 68020, 2 MiB Chip RAM and cycle-exact options with Fast RAM, JIT and FPU disabled.

```sh
cc -O2 check.c -o check -ldl
mkdir -p test
cp RIFT64.adf test-boot.adf
VIDEO=show.rgb ./check /path/to/puae_libretro.dylib test-boot.adf 6050 50 2>log
python3 verify.py --video show.rgb
```

The harness writes a trace, sampled PPMs and stereo PCM to `test/`. Allow 2.2 GB for the RGB24 capture. The verifier locates tick zero, checks the timeline and audio, then hashes all 2,150 uncropped 360 by 287 frames against the original RIFT floppy. Use the same PUAE display options and core for pixel comparisons. To run a lighter motion check, omit both `VIDEO=show.rgb` and `--video show.rgb`.

To test another edition, substitute its disk and pass `--silent` for silent playback. To test early exit, append `3463` to the RIFT64 emulator command before the redirection, then run `python3 verify.py --click 3463`. Adjust the click frame if your core boots at a different speed.

All three disks completed 2,150 consecutive display ticks. Every RIFT64 frame matched the original RIFT capture byte for byte. The recording crops the active area from PUAE, scales it four times with nearest-neighbor sampling and aligns the emulator audio to the 50 Hz timeline. PUAE approximates CPU timing. Physical hardware and Commodore Kickstart remain untested.
