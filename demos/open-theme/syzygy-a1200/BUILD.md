# Syzygy for the Amiga 1200

A two-minute native 68020 adaptation of Syzygy. The show has eight 32-beat passages at 128 BPM, including the eight quick cuts inside the crystal passage. The original Desktop ARM64 program is a different executable.

## Play

Use a PAL Amiga 1200 or equivalent with AGA, a 68020-class CPU and 2 MiB of Chip RAM. The executable requests one 634,568-byte Chip RAM hunk. Allow additional room for the operating system. Fast RAM and an FPU are unnecessary.

Boot the [ADF floppy image](https://demolab.tsilva.eu/downloads/syzygy-a1200.adf) from DF0: to start the demo automatically. If you built the Hunk yourself, transfer it in binary mode and run `Syzygy` from AmigaShell. If the file lost its execute bit, run `Protect Syzygy +e`. The program takes over the display and sound and suspends normal multitasking. Save work before starting it. Allow a moment for the textures to expand.

Press the left mouse button to return early, or let the final title fade out. This port uses Shell launch and mouse exit. It omits the original Mac keyboard controls for pausing, seeking and restarting. The show includes bright transitions, spinning views and fast cuts.

## What runs on the Amiga

The main display is 256 by 128 with six bitplanes. The renderer uses 128 by 64 texture samples, a pairwise chunky-to-planar lookup, and the blitter for doubled lines. The geometry and lettering are drawn at up to the full 256 by 128 resolution. The palette contains up to 64 colors per scene, with both halves of the AGA color registers written at full exposure.

* The sky, valley and reflected ocean use different row coordinates for parallax. The opening and closing eclipse share the same solar field.
* The orrery projects twelve rings from rotating axes. The flower uses nineteen layers of a five-petal polar function.
* The transit and temple use a moving log-polar projection into two different atlases. Repeated square apertures stand in for the full Menger distance field.
* The city combines a rolling texture with foreground towers projected from their distance. The crystal maps changing longitude onto a faceted body.
* The original harmonic sequence, arpeggio pattern, melody, drum breaks and snare builds are arranged for four Paula channels. The port combines some hits, loops precomputed chords and shortens the envelopes. The Mac feedback reverb is omitted.

The graphics data includes seven still layers derived from the original Metal shaders. The executable contains neither a recording of the show nor a streamed soundtrack. The scene and audio clocks advance over 6,000 PAL vertical blanks. Drawing a new image can take multiple blanks.

## Build

Run the following command in this directory with Python 3.11 and GNU Binutils targeting m68k-elf on PATH.

```sh
python3 build.py
```

The build calls as, ld, objcopy and nm with a default prefix of `m68k-elf-`. Set `CROSS` to change it. It links at two addresses to identify absolute relocations and writes a single AmigaDOS Hunk executable called `Syzygy`. The reference build used Binutils 2.47. The other build products are `show.o`, `show.elf` and `show.raw`.

The generated input files are included. To recreate them from the supplied image layers and instrument definitions, use NumPy 1.26.4 and Pillow 10.0.1 and run these commands first.

```sh
python3 tables.py
python3 sound.py
python3 art.py
python3 build.py
```

The source kit includes the Amiga port and its artwork inputs. It does not require the Mac program or Metal. The seven 768 by 384 panels in layers.png contain the isolated corona, relief, seascape, orrery background, flower background, extended city view and crystal. The art compiler quantizes the layers, constructs projection tables and periodic textures, then packs the data using LZ references and four rANS streams. The assembly decoder reuses the conversion-table memory as scratch space.

## Verify

```sh
python3 test.py /path/to/puae_libretro.dylib
```

The integration test needs a C compiler and a compatible [PUAE libretro core](https://docs.libretro.com/library/puae/). No emulator or ROM is included. The test boots a temporary A1200 volume with the built-in AROS ROM. It checks size, configuration, timeline progress, sampled motion, audio peaks and mouse exit. It saves logs, trace files, raw stereo audio and two final PPM files next to the script. Check that the PPM images show the shell message SYZYGY EXITED. The boot and click timings assume a similar core and host configuration.

The reference run used the A1200OG model with a 24-bit 68020, AGA, 2 MiB of Chip RAM, no Fast RAM and cycle-exact options. PUAE describes its CPU timing as approximate. Measured scene averages were 16.7, 16.7, 16.7, 16.7, 12.5, 9.4, 16.3 and 16.6 new images per second respectively. The 50 Hz recording includes the intervening held images. The full run and early exit returned to the AROS Shell. Neither a physical Amiga nor Commodore Kickstart 3.0 or 3.1 was tested.

The recording crops the emulated display to the active area, scales it four times using nearest-neighbor sampling and resamples the captured stereo audio to the 120-second timeline. The comparison sheet pairs the original Metal output on the left with emulator captures on the right at corresponding times.

The 62,992-byte executable has SHA-256 `5fbb166f39d2a96cb8e1f673a40898b5e5a75f4a1a2fbd0ebceed89473a8a46f`.
