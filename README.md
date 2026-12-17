<p align="center">
  <img src="site/mark.svg" width="72" alt="DemoLab" />
  <br />
  <!-- repo-tagline:start -->
  <strong>🎛️ Explore AI-generated 64K demos and their source 💾</strong>
  <!-- repo-tagline:end -->
</p>

# DemoLab

What can a model fit into one 64K executable? DemoLab collects demoscene programs for Apple Silicon, PlayStation, Amiga 1200, Game Boy, NES, Vectrex, ZX Spectrum 48K, IBM PC CGA and Atari 2600. Compare the same creative brief across models, inspect the cost of each run, or rebuild a favorite from source.

[![An eclipse over an ocean in Syzygy](site/stills/syzygy-0.jpg)](https://youtu.be/hmYiEN690I0)

[Watch the full YouTube playlist](https://www.youtube.com/playlist?list=PLU5SzzdL_hFI) · [Watch Syzygy on YouTube](https://youtu.be/hmYiEN690I0) · [Mac source](demos/open-theme/syzygy) · [Amiga adaptation](demos/open-theme/syzygy-a1200) · [Spectrum adaptation](demos/open-theme/syzygy-zx48k)

The shows contain flashing lights and rapid movement.

## Explore the gallery

[Open DemoLab](https://demolab.tsilva.eu/) to watch the demos and compare runs. To preview it locally, run this from the checkout root with Python 3.11 or later.

```sh
python3 build.py
```

Open `dist/index.html` in a browser. Select a demo to see its prompt, executable size, cost and token breakdown. The build chart shows how token use and cost changed over time. Download its source ZIP to build in a separate directory. New recordings like [Syzygy for Game Boy](https://demolab.tsilva.eu/syzygy/game-boy#watch) play directly in the gallery, even offline. For older YouTube embeds, use the [local HTTP preview](docs/catalog.md#preview) or open the linked video on YouTube.

## Browse the source

The tables follow the [DemoLab archive](https://demolab.tsilva.eu/#archive), with the newest model releases first. Select a demo name for its source or open its JSON file for the prompt, build command and run history. All recordings except the Apple Silicon versions use emulation.

### [Open theme](demos/open-theme)

| Model | Released | Demo source | Target platform | Bytes | Run data | Recording |
| --- | --- | --- | --- | ---: | --- | --- |
| DeepSeek 4.1 Flash 1214 | 2026-12-14 | [SINGULARITY](demos/open-theme/singularity-deepseek) | Apple Silicon | 53,176 | [JSON](data/singularity-deepseek.json) | [Watch](https://youtu.be/E7Nk7pRS4aY) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy](demos/open-theme/syzygy) | Apple Silicon | 52,688 | [JSON](data/syzygy.json) | [Watch](https://youtu.be/hmYiEN690I0) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-a1200) | Amiga 1200 | 62,992 | [JSON](data/syzygy-a1200.json) | [Watch](https://youtu.be/wZWWyctWltU) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-atari2600) | Atari 2600 | 32,768 | [JSON](data/syzygy-atari2600.json) | [Watch](https://youtu.be/2UDOwyxRK1U) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-game-boy) | Game Boy | 65,536 | [JSON](data/syzygy-game-boy.json) | [Watch](https://youtu.be/e1JJ9S7doDg) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-ibm-pc-cga) | IBM PC CGA | 60,160 | [JSON](data/syzygy-ibm-pc-cga.json) | [Watch](https://youtu.be/XeJ7fR8FxTM) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-nes) | NES | 49,168 | [JSON](data/syzygy-nes.json) | [Watch](https://youtu.be/FQeGgBmXSiI) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-ps1) | PlayStation | 47,104 | [JSON](data/syzygy-ps1.json) | [Watch](https://youtu.be/UMCyTzhZPLg) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-vectrex) | Vectrex | 32,768 | [JSON](data/syzygy-vectrex.json) | [Watch](https://youtu.be/Iw4bIEXQbsE) |
| GPT-6.3 Astra | 2026-12-11 | [Syzygy (port)](demos/open-theme/syzygy-zx48k) | ZX Spectrum 48K | 39,936 | [JSON](data/syzygy-zx48k.json) | [Watch](https://youtu.be/blGQ2l0d3G4) |
| GPT-6.3 Astra | 2026-12-11 | [TIDAL](demos/open-theme/tidal) | Amiga 1200 | 61,248 | [JSON](data/tidal.json) | [Watch](https://youtu.be/8OXlJq34LWY) |
| GPT-6.2 Astra | 2026-11-17 | [Umbra](demos/open-theme/umbra) | Apple Silicon | 53,568 | [JSON](data/umbra.json) | [Watch](https://youtu.be/rk-jRJi5O_w) |
| GPT-6.2 Sol | 2026-11-17 | [Deep Signal](demos/open-theme/deep-signal) | Apple Silicon | 55,232 | [JSON](data/deep-signal.json) | [Watch](https://youtu.be/e9BOS4wEcD0) |
| GPT-6.1 Terra | 2026-10-26 | [SINGULARITY](demos/open-theme/singularity-terra) | Apple Silicon | 52,648 | [JSON](data/singularity-terra.json) | [Watch](https://youtu.be/nG7ZDi6EUcI) |
| GPT-6.1 Sol | 2026-09-29 | [LACUNA](demos/open-theme/lacuna-sol) | Apple Silicon | 54,048 | [JSON](data/lacuna-sol.json) | [Watch](https://youtu.be/lvvVsbAp2_w) |
| GPT-6 Sol | 2026-09-22 | [AURORA](demos/open-theme/aurora) | Apple Silicon | 34,056 | [JSON](data/aurora.json) | [Watch](https://youtu.be/7LGkJLnWrhM) |
| GPT-6 Astra | 2026-09-04 | [LACUNA](demos/open-theme/lacuna-astra) | Apple Silicon | 54,096 | [JSON](data/lacuna-astra.json) | [Watch](https://youtu.be/v3jMoeSdqpc) |

### [Gunas](demos/gunas-da-ribeira)

| Model | Released | Demo source | Target platform | Bytes | Run data | Recording |
| --- | --- | --- | --- | ---: | --- | --- |
| GPT-6.3 Astra | 2026-12-11 | [Gunas](demos/gunas-da-ribeira/gunas-astra) | Apple Silicon | 52,736 | [JSON](data/gunas-astra.json) | [Watch](https://youtu.be/JpTKur14C1s) |
| GPT-6.2 Sol | 2026-11-17 | [Gunas](demos/gunas-da-ribeira/gunas-sol-62) | Apple Silicon | 55,296 | [JSON](data/gunas-sol-62.json) | [Watch](https://youtu.be/YWGt6SlyvcY) |
| GPT-6.1 Sol | 2026-09-29 | [Gunas](demos/gunas-da-ribeira/ribeira64) | Apple Silicon | 55,488 | [JSON](data/ribeira64.json) | [Watch](https://youtu.be/CmQR2mQpnS8) |
| GPT-6 Sol | 2026-09-22 | [Gunas](demos/gunas-da-ribeira/gunas-sol-60) | Apple Silicon | 53,408 | [JSON](data/gunas-sol-60.json) | [Watch](https://youtu.be/eU9NwPMbwSs) |

## Run or build a demo

On an Apple Silicon Mac with macOS 13 or later, unzip the [Syzygy macOS app](site/downloads/syzygy.app.zip) and open `Syzygy.app`. Press Escape to exit. macOS may require [approval on first launch](https://support.apple.com/en-us/102445#openanyway).

To rebuild the 52,688-byte original, copy the [Syzygy source](demos/open-theme/syzygy) to a working directory and run `sh build` with Xcode Command Line Tools and Python 3.11 installed. Launch it with `./Syzygy` or run `sh package-app.sh` to make your own app ZIP.

Open the [Z80 snapshot](https://demolab.tsilva.eu/downloads/syzygy-zx48k.z80) in a 48K Spectrum emulator, or mount the [TAP tape](https://demolab.tsilva.eu/downloads/syzygy-zx48k.tap) and enter `LOAD ""`. Press Space to exit. To rebuild it, follow the [Spectrum build guide](demos/open-theme/syzygy-zx48k/BUILD.txt).

Open the [Atari 2600 ROM](https://demolab.tsilva.eu/downloads/syzygy-atari2600.bin) in Stella as an NTSC F4 cartridge. Open the [PlayStation CHD](https://demolab.tsilva.eu/downloads/syzygy-ps1.chd) in PCSX-ReARMed.

Open the [Game Boy ROM](site/downloads/syzygy-game-boy.gb) in Gambatte. Start pauses or resumes the show. Select restarts it. The demo contains flashing images.

Run the [IBM PC COM file](https://demolab.tsilva.eu/downloads/syzygy-ibm-pc-cga.com) in DOS with CGA graphics. Load the [NES cartridge](https://demolab.tsilva.eu/downloads/syzygy-nes.nes) in an NTSC emulator with CNROM support or the [Vectrex cartridge](https://demolab.tsilva.eu/downloads/syzygy-vectrex.vec) in VecX.

Boot the [Syzygy ADF](https://demolab.tsilva.eu/downloads/syzygy-a1200.adf) or [TIDAL ADF](https://demolab.tsilva.eu/downloads/tidal.adf) from DF0: in a PAL Amiga 1200 emulator. The demos start automatically. To rebuild them, follow the guides for [Syzygy](demos/open-theme/syzygy-a1200/BUILD.md) and [TIDAL](demos/open-theme/tidal/BUILD.md).

For the other builds, use the command in each run's JSON file.

## Read the results

The size limit applies to the executable. Token totals include cached input, and reasoning tokens are part of output. GPT costs are historical API estimates. DeepSeek uses the session amount recorded by OpenCode. A single run captures one outcome for a prompt and model.

See the [catalog guide](docs/catalog.md) for field definitions, verification and video links.
