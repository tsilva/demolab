# RIFT for the Amiga 1200

A 43-second flight from a black hole through a twisting light shaft, a chrome braid, a rotating particle knot and a mechanical flower. The music and visuals run from one AmigaDOS executable. The silent edition has the same visual sequence.

## Play

For the quickest cold boot, put `RIFT64-Warp.adf` in DF0 on a PAL Amiga 1200 with AGA, a 68EC020 and 2 MiB Chip RAM. Reset with the disk inserted. The screen stays dark during preparation. The first visible frame appeared at **9.876 seconds** on the reference emulator. The complete show follows with the original RIFT64 music. Press the left mouse button to exit. You can also launch `RIFT64-Warp` directly from AmigaShell. The previous Turbo and Fast disks booted in 19.35 and 29.11 seconds on the same setup.

For the earlier release, boot `RIFT64.adf` in DF0 on a PAL Amiga 1200 with AGA, a 68EC020 and 2 MiB Chip RAM. The startup sequence launches the program. Allow about 67 seconds from reset on the reference emulator while the 68020 reconstructs the artwork and music. The original `RIFT.adf` starts in about 36 seconds and has higher fidelity audio. Use `RIFT-Silent.adf` for silent playback.

From AmigaShell, run `RIFT64`, `RIFT` or `RIFT-Silent` directly. Transfer the binary intact and use `Protect RIFT64 +e` if execute permission is missing. Save your work first. During playback the demo takes over the display and suspends normal multitasking. All music editions also use Paula. Press the left mouse button to leave early or let the final scene fade out. Expect high contrast, rapid motion and quick cuts.

## Build from a working copy

Use Python 3.11 or later and GNU Binutils targeting m68k-elf. The reference build used Binutils 2.47. Put the cross tools on PATH or set `CROSS` to an alternative prefix. Building a disk also needs `xdftool` from amitools. The commands below replace the named build products in the working directory.

```sh
python3 build.py --warp --disk
python3 build.py --turbo --disk
python3 build.py --fast --disk
python3 build.py --compact --disk
python3 build.py --disk
python3 build.py --silent --disk
```

Omit `--disk` for the standalone executable. Each ADF is an 880 KiB floppy. Warp, Turbo and Fast use DOS1 (FFS) and need the amitools Python module in the same interpreter as the build script. The other editions use DOS0. Filesystem timestamps can change an ADF hash. To verify the executable in a disk image, extract it with `xdftool RIFT64.adf read RIFT64` in a separate directory and compare it with the original.

| Reference file | Bytes | SHA-256 |
| --- | ---: | --- |
| RIFT64-Warp | 63,516 | `c90c6142690925849384853ef072f0dde26c5f8c1a6741ce88a16a74c795ed3d` |
| RIFT64-Warp.adf | 901,120 | `03bab927f8842981ddb0e19e74c2a59b2d8a0248f184ab047249d0e1b2d48c81` |
| RIFT64-Turbo | 63,424 | `b206e0734bfc16244833411535ac936ec6f4cc42b5b94e9c5add30f3409a07f7` |
| RIFT64-Turbo.adf | 901,120 | `72f4ea44c75b5df10464e3e966ffc859bb18d53b06a61a21e899a35b107937f1` |
| RIFT64-Fast | 62,852 | `7349d3d93d3bfcd8de2a0056a3a37f1b3242311c3753f55d335afddea816c6ff` |
| RIFT64-Fast.adf | 901,120 | `34b539239c7e3b6c876a7832ca96f06aeb9ce5f0abc9ff8e276a8abfd0927a18` |
| RIFT64 | 63,668 | `d76755d1e8e86845f2bbd27e72f6a218425951d35b913d2cbe2772102bb1d80c` |
| RIFT64.adf | 901,120 | `dcd95d48f25f6a8ceeea5f14edb8af60e0c561137518909c00e4d0a233406173` |
| RIFT | 319,148 | `cd3feeec2c8f2e127aca9e7deb1490d7533de4efb47ead11e3b880988a4d742a` |
| RIFT.adf | 901,120 | `4fd7f31d54d1fb6f312ac15014db00650938a736823a6847f0b60bd25f154869` |
| RIFT-Silent | 115,084 | `5f0a5ecb3794222f1227ba7508e8b5c701921e8fa239477b2999020b58e5c586` |
| RIFT-Silent.adf | 901,120 | `9ccfea32534bd35888c91d2be90be03753ff7d638c0c564ab5a1d58045f5f6f5` |

## How Warp starts in under 10 seconds

Warp uses 1,203,772 bytes of Chip RAM and leaves 484 bytes free under the 64,000-byte executable limit. The boot block reads the same standalone executable that AmigaDOS runs. Keep the ADF intact because the boot block records the file's physical sector locations.

* The disk builder places the executable near the boot tracks to shorten the first seek. The loader allocates Chip RAM and the program clears the opening buffer explicitly. A shortest-path LZ parser and byte rANS compress the program and lookup tables. A separate model packs transitions between the original percussion gain indices losslessly.
* Only the opening picture needs to be ready at tick zero. The compiled paintings in `warp/paint.bin` use the same palette indices as the compact artwork. Each record in `warp/models.bin` maps local gradients to eight residual distributions. The decoder saves its position between pictures.
* Playback begins after a 58-block prefill. The scheduler switches between audio and graphics on independent stacks, giving music priority below a 13-tick lead. The title, tunnel, braid, nebula and flower finished at ticks 86, 529, 747, 852 and 1561 in the reference run. Their first cues are 320, 642, 962, 1282 and 1602.
* The tunnel interpolates periodic lighting and depth tables. Both halves of the flower reuse the same radial calculation. Three additional ink corrections restore the reference pixels. The flower reads cached rays in order as the audio decoder reclaims that memory. Its final transpose uses samples that Paula has already played.
* A sixth particle plane lets the blitter erase the next destination while the 68020 projects the current knot. Four exposures remain visible.

## How Turbo starts in under 20 seconds

Turbo uses the Fast floppy loader and reserves 1,182,236 bytes of Chip RAM. The executable includes every asset and has 576 bytes to spare under the 64,000-byte limit.

* Only the first three scenes need to be ready at startup. The tunnel generator rotates a corrected 96 by 96 quadrant and saves the radius and angle of each ray needed for the flower.
* The build repacks all 23,300 coefficients from `compact/tape.bin` without changing their positions, signs or magnitudes. The 26,544-byte stream includes the fixed rANS tables from `turbo/models.bin`. The decoder skips runs of empty bins. The volume table and percussion data are unchanged.
* The 68020 alternates between decoding music and generating graphics on separate stacks. Once about 50 ticks of music are buffered, graphics can use the remaining time before vertical blank. The braid, nebula and flower finished at ticks 286, 561 and 1238 in the reference run. They first appear at ticks 962, 1282 and 1602. The flower borrows space in the future PCM buffer and must release it before the decoder reaches it.
* AGA uses 32-bit fetches with sprites and 64-bit fetches for the later scenes. The loader aligns the bitplanes and particle trails for both direct boot and AmigaDOS. Duplicated palette ramps let a single read continue across a color cycle.

## Fast edition

The fast build keeps the same paintings, music stream, percussion detail and animation timeline. It reserves 1,165,988 bytes of Chip RAM. Its executable includes the decoder, all assets, a small LZ unpacker and two relocation lists. The build rejects executables of 64,000 bytes or more.

* The 310-byte floppy loader reads the executable's data blocks before DOS starts, checks the sum, runs the program and then starts DOS. The startup script prints the exit message. Rebuild the disk after moving or replacing files, since the loader uses the original sector locations. The executable works independently of the loader.
* The generator caches intermediate results shared by opposite rays, interpolates fixed-point functions and skips flower columns outside the viewport. The fast correction table restores 140 rounding differences. Flat areas of the paintings take a shorter path through the same prediction model.
* AGA fetches 32 bits at a time. Both Copper lists reuse their constant instructions. The audio decoder prepares 24 transform blocks at startup, then calculates paired samples during spare frame time. It yields before vertical blank so picture updates can keep their original cadence.

## Fitting the compact edition below 64,000 bytes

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
* Six indexed fields expand into Chip RAM. In the original and silent builds the tunnel and flower each store just over half their pixels. The braid stores 69 cross-sections and reconstructs the other two thirds by rotating material indices. The 68020 decodes byte deltas with rANS and transposes the results into bitplanes. The original build reserves 943,624 bytes of contiguous Chip RAM and the silent build reserves 739,608 bytes.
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

For Warp, use the same harness and test directory. Capture the full display and the samples queued for Paula. The check fails if the first visible frame arrives at or after 10 seconds.

```sh
cp RIFT64-Warp.adf test-boot.adf
FAST_PCM=1 VIDEO=show.rgb ./check /path/to/puae_libretro.dylib test-boot.adf 3200 100 2>log
python3 verify.py --warp --video show.rgb
```

On the packaged Warp disk, tick zero occurred at frame 488 and the first visible image at frame 493 (9.876 seconds at 49.920410 Hz). All 2,150 frames and 336,128 decoded mono samples matched on both the boot disk and a separate AmigaDOS launch. Normal completion and an early click at frame 1000 returned to AmigaDOS. The timing margin is about 0.12 seconds on this emulator. ROM and drive timing can change the result.

For Turbo, use the same compiled harness and test directory. The verifier requires the first visible frame before 20 seconds and compares all upcoming Paula samples against RIFT64.

```sh
cp RIFT64-Turbo.adf test-boot.adf
FAST_PCM=1 VIDEO=show.rgb ./check /path/to/puae_libretro.dylib test-boot.adf 3700 50 2>log
python3 verify.py --turbo --video show.rgb
```

On the packaged Turbo disk, tick zero occurred at frame 961 and the first visible image at frame 966 (19.351 seconds from reset at 49.920410 Hz). All 2,150 frames and 336,128 decoded mono samples matched on both the boot disk and a separate AmigaDOS launch. Normal completion and an early click at frame 1500 both returned to AmigaDOS.

For the Fast disk, use the same compiled harness and test directory. This check captures the next samples in Chip RAM on every tick and compares them with the decoded RIFT64 reference. It also checks the first visible frame against the 30-second limit using the core's reported frame rate.

```sh
cp RIFT64-Fast.adf test-boot.adf
FAST_PCM=1 VIDEO=show.rgb ./check /path/to/puae_libretro.dylib test-boot.adf 4150 50 2>log
python3 verify.py --fast --video show.rgb
```

The packaged fast disk reached tick zero at frame 1448 and the first visible image at frame 1453 (29.106 seconds at 49.920410 Hz). The earlier disk reached tick zero at frame 3343 and the first visible image at frame 3348 (67.067 seconds). All 2,150 uncropped frames and all 336,128 decoded mono samples matched. An early mouse click at emulator frame 1800 returned to AmigaDOS, as did normal completion.

The harness writes a trace, sampled PPMs and stereo PCM to `test/`. Allow 2.2 GB for the RGB24 capture. The verifier locates tick zero, checks the timeline and audio, then hashes all 2,150 uncropped 360 by 287 frames against the original RIFT floppy. Use the same PUAE display options and core for pixel comparisons. To run a lighter motion check, omit both `VIDEO=show.rgb` and `--video show.rgb`.

To test another edition, substitute its disk and pass `--silent` for silent playback. To test early exit, append `3463` to the RIFT64 emulator command before the redirection, then run `python3 verify.py --click 3463`. Adjust the click frame if your core boots at a different speed.

All six disks completed 2,150 consecutive display ticks. Every RIFT64 frame matched the original RIFT capture byte for byte. The recording crops the active area from PUAE, scales it four times with nearest-neighbor sampling and aligns the emulator audio to the 50 Hz timeline. PUAE approximates CPU timing. Physical hardware and Commodore Kickstart remain untested.
