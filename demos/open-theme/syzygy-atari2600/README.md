# SYZYGY for Atari 2600

A 32 KiB F4 cartridge for an NTSC VCS. Open Syzygy.bin in Stella with NTSC and F4 selected if automatic detection is unavailable. Reset restarts the piece. The 7,200-frame performance loops continuously.

Rebuild with Python 3.10 or later and DASM 2.20.18 on PATH. From this folder run `python3 build.py`. Alternatively set DASM to the path to the assembler. The intermediate code, listing and symbol table are safe to remove.

The reference is the original GPT-6.3 Astra [Apple silicon Syzygy](https://demolab.tsilva.eu/syzygy/apple-silicon), specifically world.metal and score.h. The cartridge reinterprets its eclipse, orrery, passage, sponge, bloom, city, crystal montage and ocean ending. It has no recorded audio or video.

* art.py evaluates 32 phases per graphics bank, sharing the opening and closing eclipse bank. It compresses the fields with a dictionary of half-width playfield patterns.
* kernel.asm reloads PF0, PF1 and PF2 twice on each visible line. Three scanlines form a logical row. The TIA players carry drifting stars.
* player.asm runs the 1,024-step score, controls the montage, animates color and selects F4 banks. score.py arranges the harmony, motifs, bass and percussion for two TIA voices. Pitch, detail and motion are necessarily approximate.

Tested in the Stella libretro core. Physical cartridge and console testing remain outstanding.
