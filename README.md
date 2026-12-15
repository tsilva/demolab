<p align="center">
  <img src="site/mark.svg" width="72" alt="DemoLab" />
  <br />
  <!-- repo-tagline:start -->
  <strong>🎛️ Explore AI-generated 64K demos and their source 💾</strong>
  <!-- repo-tagline:end -->
</p>

# DemoLab

What can a model fit into one 64K executable? DemoLab collects demoscene programs for Apple silicon and Amiga 1200. Compare the same creative brief across models, inspect the cost of each run, or rebuild a favorite from source.

[![An eclipse over an ocean in Syzygy](site/stills/syzygy-0.jpg)](https://youtu.be/hmYiEN690I0)

[Watch Syzygy on YouTube](https://youtu.be/hmYiEN690I0) · [Mac source](demos/syzygy) · [Amiga adaptation](demos/syzygy-a1200)

The shows contain flashing lights and rapid movement.

## Explore the gallery

With Python 3.11 or later, run this from the checkout root.

```sh
python3 build.py
```

Open `dist/index.html` in a browser. Select a demo to see its prompt, original size and checksum, cost, token breakdown, and a timeline of calls and tool activity. Download its source ZIP to build in a separate directory. For YouTube playback, use the [local HTTP preview](docs/catalog.md#preview) or open the linked video on YouTube.

## Browse the source

Eight Mac runs use an open brief. Four more take on the same theme in Porto. The two Amiga programs have separate briefs and were recorded in emulation.

| Demo | Model | Executable | Run data | Recording |
| --- | --- | ---: | --- | --- |
| [Syzygy](demos/syzygy) | GPT-6.3 Astra | 52,688 B | [JSON](data/syzygy.json) | [Watch](https://youtu.be/hmYiEN690I0) |
| [Umbra](demos/umbra) | GPT-6.2 Astra | 53,568 B | [JSON](data/umbra.json) | [Watch](https://youtu.be/rk-jRJi5O_w) |
| [Deep Signal](demos/deep-signal) | GPT-6.2 Sol | 55,232 B | [JSON](data/deep-signal.json) | [Watch](https://youtu.be/e9BOS4wEcD0) |
| [SINGULARITY](demos/singularity-deepseek) | DeepSeek 4.1 Flash 1214 | 53,176 B | [JSON](data/singularity-deepseek.json) | [Watch](https://youtu.be/E7Nk7pRS4aY) |
| [LACUNA](demos/lacuna-sol) | GPT-6.1 Sol | 54,048 B | [JSON](data/lacuna-sol.json) | [Watch](https://youtu.be/lvvVsbAp2_w) |
| [SINGULARITY](demos/singularity-terra) | GPT-6.1 Terra | 52,648 B | [JSON](data/singularity-terra.json) | [Watch](https://youtu.be/nG7ZDi6EUcI) |
| [AURORA](demos/aurora) | GPT-6 Sol | 34,056 B | [JSON](data/aurora.json) | [Watch](https://youtu.be/7LGkJLnWrhM) |
| [LACUNA](demos/lacuna-astra) | GPT-6 Astra | 54,096 B | [JSON](data/lacuna-astra.json) | [Watch](https://youtu.be/v3jMoeSdqpc) |
| [Gunas](demos/gunas-astra) | GPT-6.3 Astra | 52,736 B | [JSON](data/gunas-astra.json) | [Watch](https://youtu.be/JpTKur14C1s) |
| [Gunas-da-Ribeira](demos/gunas-sol-62) | GPT-6.2 Sol | 55,296 B | [JSON](data/gunas-sol-62.json) | Pending |
| [Ribeira64](demos/ribeira64) | GPT-6.1 Sol | 55,488 B | [JSON](data/ribeira64.json) | Pending |
| [gunas-da-ribeira](demos/gunas-sol-60) | GPT-6 Sol | 53,408 B | [JSON](data/gunas-sol-60.json) | Pending |
| [Syzygy (Amiga 1200)](demos/syzygy-a1200) | GPT-6.3 Astra | 62,992 B | [JSON](data/syzygy-a1200.json) | [Watch](https://youtu.be/wZWWyctWltU) |
| [TIDAL (Amiga 1200)](demos/tidal) | GPT-6.3 Astra | 61,248 B | [JSON](data/tidal.json) | Pending |

## Build a demo

On an Apple silicon Mac with Xcode Command Line Tools and Python 3.11, copy the [Syzygy folder](demos/syzygy) to a working directory. Run `sh build` inside that copy, then launch `./Syzygy`. Press Escape to exit. The Mac original occupies 52,688 bytes. Its Amiga adaptation uses 62,992 bytes and a different rendering engine.

For the other builds, use the command in each run's JSON file. The Amiga projects include generated assets and separate instructions for [Syzygy](demos/syzygy-a1200/BUILD.md) and [TIDAL](demos/tidal/BUILD.md). You need GNU Binutils targeting m68k-elf to assemble them.

## Read the results

The size limit applies to the executable. Token totals include cached input, and reasoning tokens are part of output. GPT costs are historical API estimates. DeepSeek uses the session amount recorded by OpenCode. A single run captures one outcome for a prompt and model.

See the [catalog guide](docs/catalog.md) for field definitions, verification and video links.
