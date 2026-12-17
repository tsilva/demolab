# Production delivery

Successful push CI on `main` starts the website release. A manual dispatch
also requires successful push CI for the exact current commit. Use a manual
release to force a full asset transfer after a missing object or a failed
incremental handoff. A dispatch with `cache_audit` checks the current live
release without a build, promotion or purge.

## Release sequence

1. The shared static handoff and Vercel staging jobs validate the current
   repository, branch, CI run and attempt. They independently package the
   gallery in GitHub Actions. Only the staged build is eligible for promotion.
2. The static build keeps HTML, the public catalog JSON, versioned HLS playlists, robots and sitemap
   at Vercel. Every page includes its exact release ID and immutable manifest
   URL. Scripts, styles, icons, stills, previews, full recordings, downloads and
   source ZIPs live under content-addressed paths at
   `https://assets-demolab.tsilva.eu`. A final `?v=<SHA-256>` identifies
   the bytes. Legacy asset paths redirect without caching the redirect.
   The [upload Worker](https://github.com/tsilva/.github/blob/d95577b3888478aa5d2fd8e8ddc187066f6273ce/.github/actions/publish-r2-assets/demolab-worker.mjs#L4)
   limits each object to 16 MiB. The gallery handoff reads the public
   [recording archive](catalog.md#full-recordings), verifies each file and
   each part against `recordings.json`, and splits the original streams at
   keyframes without re-encoding. The Vercel job independently computes the
   same manifest from the checked-in hashes without downloading the archive.
   The player uses native HLS or MediaSource to load the R2 parts on demand.
   A portable build uses the single-file `<slug>.full.mp4` fallback.
3. The isolated publisher starts setup alongside packaging. It requires a
   successful preparation job and one verified archive for the current
   repository, commit, run and attempt before any writes. It verifies the storage metadata and checksum of
   every omitted object before creating missing keys. Its previous index is
   an optimization hint. It cannot replace or delete published objects.
   The public reader checks the manifest, bytes, cache policy, CORS, download
   names and video ranges without a deployment credential. A challenge,
   missing file or mixed deployment stops promotion.
4. The promoter rechecks the push CI, current tip, project and domains. It
   requires the same manifest in the staged Vercel metadata, handoff and
   complete public receipt. Transient reads have bounded
   retries. An interrupted promotion request is never replayed. Every
   configured alias must point to the exact staged deployment before purge.
   Vercel Git deployments remain disabled.
5. The anonymous homepage has a one-day Cloudflare lifetime. Browsers must
   revalidate. The preflight checks the live policy and warms the previous
   release. After alias confirmation the isolated purge targets only
   `https://demolab.tsilva.eu/`. Live checks require matching-location
   replacement before expiry, bypasses for excluded requests, the new
   release marker and successful responses for the matching bundles.
   Mixed-case HTTP/1.1 requests also have to bypass the cache. A persistent
   connection provides a second way to observe the same location across
   promotion. The browser must still see the current release as a cache hit.
   Detail pages bypass HTML caching. Lighthouse and daily cache checks run
   independently of production delivery.

## Access and recovery

The project-scoped Vercel deployment token stays in the main-only
`Production` environment as a deployment bootstrap credential. The static
gallery has no application secrets. The OIDC publisher is restricted to the
registered website workflow. Cache inspection and purge use separate
pinned no-checkout workflows. Keep their exact Infisical access pins
synchronized with reviewed changes.

If a release fails before promotion, confirm the prior alias and rerun from
the current verified commit. If failure follows promotion, inspect the
actual public release before retrying. Restore the known-good gallery
through a fresh full release using the verified pipeline and repeat the
same purge and live checks. Keep every live and retained rollback manifest
and its assets, including a grace period for already open pages. Never
delete assets from the release job.

Run `npm test`, then `python3 -B -m unittest discover -s tests` and
`python3 -B -m unittest discover -s .github/scripts -p 'test_production_delivery*.py'`.
Check [the workflow](../.github/workflows/production-delivery.yml) and
the [catalog requirements](catalog.md) before changing any download.
