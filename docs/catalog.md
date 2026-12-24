# Catalog guide

## Preview

Use Python 3.11 or later and Node.js 26 with npm. The site has no runtime package dependencies.

```sh
npm test
npm run dev -- --port auto
```

Open the printed loopback address. Stop the server with Ctrl+C. Rebuild and reload after edits. The generated `dist` directory is disposable. The build adds content hashes to script and stylesheet URLs so returning visitors load changed files immediately. [Production delivery](production-delivery.md) builds a fresh copy from a verified commit.

## Add a run

1. Choose the gallery theme. For `group` set to `Open theme`, put the build inputs under `demos/open-theme/<slug>/`. For `Porto`, use `demos/gunas-da-ribeira/<slug>/`. All target platforms use the same layout. Build from a separate copy. Everything in the source folder goes into the ZIP. Leave out executables, private metadata, development logs, credentials and recordings.
2. Add three representative JPEG frames to `site/stills/`, named `<slug>-0.jpg` through `<slug>-2.jpg`. The first is the cover and supplies the background color on the demo page. The selected thumbnail is highlighted until playback starts.
3. Add a matching `data/<slug>.json` using [Syzygy](../data/syzygy.json) as an example. Use a unique lowercase slug. Include the build command, output name and original SHA-256. A regenerated Mach-O UUID or ad hoc signature can change the checksum.
4. Prepare [both full recordings](#full-recordings) before releasing the run. Use [Syzygy for Game Boy](../data/syzygy-game-boy.json) as the example for `recordingSha256` and `youtubeId`.
5. For a port, add a file visitors can open directly on the target system or in its emulator. Record its extension, button label and SHA-256 in `download`. Boot or run the packaged file before adding it to `site/downloads/`.
6. Run the tests and open the entry from the gallery. Verify the playable download, source archive, trajectory chart, comparison view, and the actual player when linked. Check playback at phone width, then use the Fullscreen button below the video. Browsers without native fullscreen expand the player to fill the page viewport.

For RIFT64, use the [fast build](../demos/open-theme/rift64/BUILD.md) and its complete DOS1 ADF. The boot block loads the executable directly from its disk sectors. Rebuilding the filesystem separately would invalidate those locations. The gallery checks both DOS0 and DOS1 boot blocks.

For the original Game Boy, publish the uncompressed `.gb` cartridge with the label **GB ROM**. Follow the [Syzygy build instructions](../demos/open-theme/syzygy-game-boy/README.md) to reproduce the cartridge and check playback in Gambatte.

## Gallery and comparisons

The gallery groups runs by creative theme. Use `group` for Open theme or Porto and `platform` for the target hardware. Ports inherit their original theme and identify the original run by slug in `portOf`.

For demos with ports, the Ports list shows every version, including the current page. The source carries the Original badge. Add each new platform's launch month (`YYYY-MM`) to `platformLaunch` in `site/app.js`. The list shows the hardware launch year and sorts by launch month, newest first. Undated platforms appear last.

Search covers all sections and matches demos, models, platforms, harness names and versions. The size limit counts the executable and its embedded assets. All Syzygy ports fit within 65,536 bytes. The Spectrum run measures the 39,936-byte show.bin loaded into RAM. The primary [Z80 snapshot](../site/downloads/syzygy-zx48k.z80) starts the program directly in an emulator. Its optional [TAP tape](../site/downloads/syzygy-zx48k.tap) includes the BASIC loader and tape framing. `tapeSha256` records the checksum of the complete tape.

The `download` record identifies the primary file at `site/downloads/<slug>.<extension>`. The build checks its SHA-256 and verifies the executable size and hash directly for ROMs and COM files. For disk, tape and snapshot downloads, `bytes` and the run-level `sha256` describe the original executable inside. Use `xdftool` to extract and compare an Amiga executable, `chdman extractcd` to compare a PlayStation disc with its original BIN/CUE, and the [Spectrum verification instructions](../demos/open-theme/syzygy-zx48k/BUILD.txt) to check a Z80 snapshot.

For the Apple Silicon Syzygy download, run `sh build` and then `sh package-app.sh` in a working copy of its source folder. The script packages the executable as an ad hoc signed `Syzygy.app` inside `syzygy.app.zip`. Record the signed binary's size and hash under `download.executable` because signing the app changes the binary on disk. The run-level size and hash describe the original build. Check the signature after extracting the archive with `codesign --verify --strict Syzygy.app` and run the Metal and audio smoke test with `Syzygy.app/Contents/MacOS/Syzygy --check`.

To package a new Amiga floppy, assemble the [boot block](../tools/amiga-floppy-boot.s) with GNU Binutils targeting m68k-elf. Run these commands in the directory containing the built Hunk with `xdftool` from amitools on PATH. Substitute the demo's executable name for `Syzygy` and use the path to your checkout. The ADF filesystem timestamps can vary between builds.

```sh
m68k-elf-as --register-prefix-optional -m68000 -o boot.o /path/to/demolab/tools/amiga-floppy-boot.s
m68k-elf-objcopy -O binary -j .text boot.o boot.bin
printf 'SYS:Syzygy\n' > startup-sequence
xdftool Syzygy.adf format Syzygy DOS0 + makedir S + write startup-sequence S \
  + write Syzygy + boot write boot.bin
```

Record `harness` and `harnessVersion` on each run using the app and version active during that build. These fields describe Codex Desktop or OpenCode independently of the model release or the API provider. An app update can change the harness version between runs of the same model.

The [open theme](https://demolab.tsilva.eu/#compare/open) and [Porto](https://demolab.tsilva.eu/#compare/porto) tables show the target platform for each run. Search for a platform or sort by that column. Links for LACUNA and SINGULARITY prefill the search field with the shared title. The former Amiga comparison link searches for Amiga 1200. Open a demo to read its prompt or brief, explore its build trajectory and download its source. Use the [JSON catalog](https://demolab.tsilva.eu/catalog.json) for individual model calls, tool events and build instructions. Select a column to sort or reverse the order within each section. The default shows the newest model first.

For a new model, add the exact model ID to `MODEL_RELEASES` in `build.py`. Check the [Models.dev catalog](https://models.dev/api.json) for the OpenAI or OpenRouter entry's `release_date`. Use the specific variant, including the DeepSeek revision. The generated catalog exports this as `released`. Build dates and price snapshots have separate fields. The build derives `sourcePath` from the theme and slug for both the GitHub link and ZIP contents. The public URL starts with the original title and target platform, such as [Syzygy for ZX Spectrum 48K](https://demolab.tsilva.eu/syzygy/zx-spectrum-48k). When multiple runs share both, a third segment identifies the model, as in [Gunas](https://demolab.tsilva.eu/gunas/apple-silicon/gpt-6-3-astra). The build publishes each `path` as a static HTML page and includes it in the sitemap. Append `#watch` to play a recording. The older `#run/<slug>` and `#run/<slug>/watch` links still resolve. The `data/<slug>.json` and `sources/<slug>.zip` paths still use the original slug. Keep the two source tables in the root README in gallery order, newest model release first.

The homepage and demo pages share the title lettering in `site/hero.js`. For new characters, add a path to `sceneLetters` on a 100-unit grid and set its width in `letterWidths` if it differs from 82. The renderer falls back to plain text for unsupported characters. The catalog test checks that all published titles have artwork.

## Full recordings

Publish the original capture on R2 and YouTube. Keep the master outside Git and the source ZIP. Preserve the capture resolution, frame timing and audio. For a silent demo such as AURORA, set `audio` to `Silent`.

1. Prepare an H.264 recording with optional AAC-LC audio. With FFmpeg and ffprobe installed, run `python3 tools/prepare_recording.py <slug> <capture.mp4> <recordings-tag> <output-directory>`. Use a release tag such as `recordings-2026-12-17`. The command copies the encoded streams to a fast-start MP4, verifies their hashes, resolution and duration, and prints the entry to merge into [recordings.json](../recordings.json). Keep one complete index at the beginning of each file. Fragmented MP4s can force browsers to request dozens of byte ranges before playback. The direct recording limit is 512,000,000 bytes. Keep the original quality and resolve any capacity issue before publishing.
2. After approval, add the generated `<slug>-faststart.mp4` to a public recording prerelease in this repository. The `asset` field identifies the filename without its extension. Older records default to the run slug. Verify the uploaded SHA-256 against the entry before publishing. The [first archive](https://github.com/tsilva/demolab/releases/tag/recordings-2026-12-17) contains 21 recordings. Keep published files available so older builds remain reproducible.
3. Check for an existing upload. After approval of the post and audience, publish the master on YouTube, allow embedding and add it to the [DemoLab playlist](https://www.youtube.com/playlist?list=PLU5SzzdL_hFI). Verify the public title, platform, model, playback and playlist entry. Set `youtubeId` to its unique 11-character ID and link the video in the README. The site build never posts to YouTube.
4. Supply a separate fast-start H.264 fallback at `site/hero/<slug>.full.mp4` within the 16 MiB object limit. Set `recordingSha256` to this file's SHA-256. The offline gallery uses this copy. The live player requests the original MP4 directly from R2. The Play button calls `video.play()` immediately so playback can begin as soon as the first frames are ready. Autoplay alone can wait for a much larger buffer. Keep the playlist in the site header and individual video links in the README. The run page uses native video controls and falls back to YouTube if the MP4 fails.
5. For a local streaming test, place the archived MP4s you want to test in one directory and run `npm run dev -- --port auto --masters <directory>`. Test Play, `#watch`, seeking, native fullscreen and returning to stills. Verify decoded video dimensions against `resolution` and check audio through the end. Direct links may need a tap to enable sound. The default local build plays the offline copies without fetching the archive.

## Featured recordings

The homepage rotates through muted excerpts every seven seconds. Select a thumbnail to jump to a demo, or use the arrows to step through the reel. Both controls keep the current play or pause setting. Only the active slide loads video. The slideshow pauses offscreen or in a hidden tab. Reduced motion and data saver start on a still until the visitor chooses Play. Watch demo opens the full recording. Build details opens the run page.

To feature a run, add its slug to `featuredIds` in `site/hero.js` in presentation order. Supply a six to seven second silent H.264 MP4 with fast start and a JPEG of the first frame under `site/hero/<slug>.{mp4,jpg}`. The build adds content hashes to both filenames and exports their URLs in `preview`. Run `npm test` to check the published assets.

| Run | Start in recording (s) | Source length (s) | Preview speed |
| --- | ---: | ---: | ---: |
| syzygy | 109.30 | 2.5 | 40% |
| gunas-astra | 18.55 | 4.2 | ⅔ speed |
| syzygy-a1200 | 12.90 | 2.5 | 40% |
| singularity-deepseek | 36.00 | 6.4 | 100% |
| tidal | 16.50 | 6.4 | 100% |

## Interpret the trajectory

Times are seconds from the start of the creation turn or OpenCode build session. `duration` measures the recording. `seconds` measures the build session, including testing. Syzygy port briefs summarize the requests. Each port uses the original Apple Silicon demo as its reference. The Atari and PlayStation builds shared one session. We split it after the Atari recording command, before the first PlayStation source files. Initial setup counts toward Atari, and final packaging and checks for both count toward PlayStation. IBM PC CGA, NES and Vectrex also shared a session. The first phase ends with CGA packaging and the second ends after NES packaging. Vectrex includes final checks and packaging for the trio. Each call appears once. These times measure consecutive phases, including tools and setup, so costs are estimates for the work in each phase. The Amiga port had a flexible size target. The Mac prompts are reproduced as given.

The RIFT64 download and executable metadata describe the optimized build. Its brief includes the later cold boot target. The trajectory and cost cover the two original creation turns, building RIFT and reducing it below 64,000 bytes. They exclude the pause between requests, the subsequent startup optimization and release work. The cost estimate uses the same historical GPT-6.3 Astra rates as TIDAL.

Each `calls` row has six fields in order.

| Field | Meaning |
| --- | --- |
| Elapsed | Seconds when usage was recorded |
| Uncached | Input tokens outside the cache |
| Cached | Input tokens served from cache |
| Output | All output tokens, including reasoning |
| Reasoning | Subset of output counted as reasoning |
| USD | Recorded cost or estimate for this call |

For GPT runs multiply uncached input, cached input and output by their respective stored rates per million tokens, sum and divide by one million. The Syzygy port estimates reuse the Mac Astra reference rates. Estimates exclude subscriptions and separate tool charges. Each reference date describes the price snapshot.

The optional `sessionExtra` has the same five quantities after elapsed time. It reconciles the recorded session total with the sum of the calls. The DeepSeek session includes an additional 473 uncached input tokens, 10 output tokens and $0.0000523. Only session totals include this difference.

Each `actions` row pairs elapsed seconds with a broad activity label. The labels come from tool names and command patterns. One invocation can combine several activities. They do not prove that a command succeeded. The public dataset excludes raw transcripts, hidden reasoning, tool contents and session identifiers.

## Verify a static build

The **Package static gallery** workflow can build a short-lived archive for independent verification after CI passes on the current main commit. It uses no deployment credentials and refuses projects that require runtime configuration. It never deploys. Run `sha256sum -c SHA256SUMS` inside the downloaded artifact directory before inspecting the prebuilt files. The archive name identifies the commit and run attempt. The standard [Production workflow](production-delivery.md) handles automated delivery separately.
