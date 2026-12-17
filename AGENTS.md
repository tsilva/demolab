# DemoLab

## Recordings

- For every new run, prepare a full web recording for R2 and publish the master to the DemoLab YouTube playlist after approval of the post and audience. Follow the [catalog guide](docs/catalog.md#full-recordings). Verify both destinations and keep the YouTube link available alongside native playback.

## Playable downloads

- Give every port a primary download that opens or boots directly on the target system or in a common emulator. Keep the Source ZIP available separately.
- Use a bootable ADF with an automatic startup sequence for Amiga 1200, a single CHD disc image for PlayStation, a Z80 snapshot for ZX Spectrum 48K, a COM executable for DOS, and a native ROM for cartridge systems (uncompressed `.gb` for Game Boy). Keep existing compatibility download URLs when changing the primary format.
- Package Apple Silicon downloads as a ZIP containing a Finder-launchable app. Record any signing and first-launch requirements on the run page.
- Record the packaged file's SHA-256 separately from the executable's size and SHA-256. Test the packaged file on the target system or in an emulator, document how to launch it on the run page, and follow the [catalog guide](docs/catalog.md).
- After publishing download changes, verify the run pages and download checksums over HTTPS on `demolab.tsilva.eu`. Follow the [Production delivery workflow](docs/production-delivery.md).
