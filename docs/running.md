# Run and build DemoLab demos

## Explore the gallery

[Open DemoLab](https://demolab.tsilva.eu/) to watch the demos and compare runs. To preview it locally, run this from the checkout root with Python 3.11 or later.

```sh
python3 build.py
```

Open `dist/index.html` in a browser. The [live gallery](https://demolab.tsilva.eu/) streams each recording at its original resolution from R2. The offline gallery uses smaller copies. A YouTube link sits below each player. Select a demo to see its prompt, executable size, cost and token breakdown. The build chart shows how token use and cost changed over time. Download its source ZIP to build in a separate directory.

## Run or build a demo

On an Apple Silicon Mac with macOS 13 or later, unzip the [Syzygy macOS app](../site/downloads/syzygy.app.zip) and open `Syzygy.app`. Press Escape to exit. macOS may require [approval on first launch](https://support.apple.com/en-us/102445#openanyway).

To rebuild the 52,688-byte original, copy the [Syzygy source](../demos/open-theme/syzygy) to a working directory and run `sh build` with Xcode Command Line Tools and Python 3.11 installed. Launch it with `./Syzygy` or run `sh package-app.sh` to make your own app ZIP.

Open the [Z80 snapshot](https://demolab.tsilva.eu/downloads/syzygy-zx48k.z80) in a 48K Spectrum emulator, or mount the [TAP tape](https://demolab.tsilva.eu/downloads/syzygy-zx48k.tap) and enter `LOAD ""`. Press Space to exit. To rebuild it, follow the [Spectrum build guide](../demos/open-theme/syzygy-zx48k/BUILD.txt).

Open the [Atari 2600 ROM](https://demolab.tsilva.eu/downloads/syzygy-atari2600.bin) in Stella as an NTSC F4 cartridge. Open the [PlayStation CHD](https://demolab.tsilva.eu/downloads/syzygy-ps1.chd) in PCSX-ReARMed.

Open the [Game Boy ROM](../site/downloads/syzygy-game-boy.gb) in Gambatte. Start pauses or resumes the show. Select restarts it. The demo contains flashing images.

Run the [IBM PC COM file](https://demolab.tsilva.eu/downloads/syzygy-ibm-pc-cga.com) in DOS with CGA graphics. Load the [NES cartridge](https://demolab.tsilva.eu/downloads/syzygy-nes.nes) in an NTSC emulator with CNROM support or the [Vectrex cartridge](https://demolab.tsilva.eu/downloads/syzygy-vectrex.vec) in VecX.

Boot the [RIFT64 ADF](https://demolab.tsilva.eu/downloads/rift64.adf) from DF0 on a PAL Amiga 1200 with 2 MiB of Chip RAM. The optimized build starts automatically. In PUAE, the first image appeared 29.11 seconds after reset. Left-click to exit. See the [RIFT64 build guide](../demos/open-theme/rift64/BUILD.md) for the other editions and pixel comparison.

Boot the [Syzygy ADF](https://demolab.tsilva.eu/downloads/syzygy-a1200.adf) or [TIDAL ADF](https://demolab.tsilva.eu/downloads/tidal.adf) from DF0: in a PAL Amiga 1200 emulator. The demos start automatically. To rebuild them, follow the guides for [Syzygy](../demos/open-theme/syzygy-a1200/BUILD.md) and [TIDAL](../demos/open-theme/tidal/BUILD.md).

For the other builds, use the command in each run's JSON file.
