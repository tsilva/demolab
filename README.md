<p align="center">
  <img src="logo.png" width="280" alt="DemoLab logo" />
  <br />
  <!-- repo-tagline:start -->
  <strong>🎛️ Explore AI-generated 64K demos and their source 💾</strong>
  <!-- repo-tagline:end -->
</p>

<p align="center">
  <a href="https://github.com/tsilva/demolab/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/tsilva/demolab/ci.yml?branch=main&amp;label=CI" alt="CI workflow status on main" /></a>
  <a href="https://github.com/tsilva/demolab/actions/workflows/production-delivery.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/tsilva/demolab/production-delivery.yml?branch=main&amp;label=Deploy" alt="Production delivery workflow status on main" /></a>
  <a href="https://github.com/tsilva/demolab/blob/main/docs/catalog.md"><img src="https://img.shields.io/badge/Node.js-26-blue" alt="Node.js 26" /></a>
</p>

What can a model fit into a 64K executable? [Explore DemoLab](https://demolab.tsilva.eu/) to compare demos built from the same brief, from Apple Silicon to the Atari 2600. Select a demo to see its prompt, build chart, cost and executable size.

**The recordings contain flashing lights and rapid movement.**

[![Watch Syzygy on YouTube](site/stills/syzygy-0.jpg)](https://youtu.be/hmYiEN690I0)

[Full playlist](https://www.youtube.com/playlist?list=PLU5SzzdL_hFI) · [Run or rebuild a demo](docs/running.md) · [Catalog guide](docs/catalog.md)

## Read the results

The size limit applies to the executable. Token totals include cached input, and reasoning tokens are part of output. GPT costs are historical API estimates. DeepSeek uses the session amount recorded by OpenCode. A single run captures one outcome for a prompt and model.

<details>
<summary>Browse the source and run data for every demo</summary>

## Browse the source

The tables follow the [DemoLab archive](https://demolab.tsilva.eu/#archive), with the newest model releases first. Select a demo name for its source or open its JSON file for the prompt, build command and run history. All recordings except the Apple Silicon versions use emulation.

### [Open theme](demos/open-theme)

| Model | Released | Demo source | Target platform | Bytes | Run data | Recording |
| --- | --- | --- | --- | ---: | --- | --- |
| DeepSeek 4.1 Flash 1214 | 2026-12-14 | [SINGULARITY](demos/open-theme/singularity-deepseek) | Apple Silicon | 53,176 | [JSON](data/singularity-deepseek.json) | [Watch](https://youtu.be/E7Nk7pRS4aY) |
| GPT-6.3 Astra | 2026-12-11 | [RIFT64](demos/open-theme/rift64) | Amiga 1200 | 63,516 | [JSON](data/rift64.json) | [Watch](https://youtu.be/VXMBMJnZF6A) |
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

</details>
