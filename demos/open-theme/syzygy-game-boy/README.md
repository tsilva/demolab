# Syzygy for Game Boy

Open `Syzygy.gb` in Gambatte in original Game Boy (DMG) mode. The two-minute show starts automatically and loops. Press **Start** to pause or resume and **Select** to restart. The transitions contain flashing images.

## Build

Extract the source ZIP into a separate directory. The reference build uses Python 3.11 with NumPy 1.26.4, SciPy 1.17.1 and Pillow 10.0.1. Put RGBDS 1.0.4 (`rgbasm`, `rgblink` and `rgbfix`) on PATH, then run this command inside the extracted `syzygy-game-boy` folder.

```sh
python3 build.py
```

The output is a 65,536-byte MBC1 ROM with four banks and no external RAM. Intermediate files are generated in the same directory. Check for the opening eclipse, rotating rings, tunnel, corridor, flower, skyline, crystal montage and closing eclipse. Test the controls and let the show play through one loop. Playback has been checked in Gambatte. Physical hardware remains untested.

## Adaptation

This port follows the Apple Silicon original's `world.metal` and `score.h`. All build inputs are included here. The cartridge runs at 160 × 144 in four shades. The gallery capture applies a green display palette and enlarges each pixel sixfold.

- `art.py` draws the scenes and shares a limited set of tiles across the animation phases.
- `build.py` prepares sprite paths, lettering, ripples and the perspective road before assembling the cartridge.
- `score.py` arranges the music for two pulse channels, wave bass and noise percussion.
- `show.asm` plays the score, selects tile maps, moves sprites and scrolls individual scanlines. Seven display frames per sixteenth note keep the 1,024 steps close to 128 BPM. The full loop takes 7,168 frames, including scene changes.
