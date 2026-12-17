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
2. The static build keeps HTML, the public catalog JSON, robots and sitemap
   at Vercel. Every page includes its exact release ID and immutable manifest
   URL. Scripts, styles, icons, stills, previews, full recordings, downloads and
   source ZIPs live under content-addressed paths at
   `https://assets-demolab.tsilva.eu`. A final `?v=<SHA-256>` identifies
   the bytes. Legacy asset paths redirect without caching the redirect.
   The [upload Worker](https://github.com/tsilva/.github/blob/94372a45d5bd31001d942b05a3b75ced9cc07a52/.github/actions/publish-r2-assets/demolab-worker.mjs)
   accepts ordinary uploads up to 16 MiB. For original MP4s, the manifest
   specifies a key ending in `hero/<asset>.recordings-YYYY-MM-DD.mp4`, the
   size and SHA-256. The asset name defaults to the run slug. New captures use
   `<slug>-faststart` to preserve older URLs and put the complete index first.
   The authenticated Worker imports missing files directly
   from the corresponding [public recording release](catalog.md#full-recordings)
   into R2 with a conditional write and checksum validation. This keeps
   video bytes out of the Actions handoff and Vercel. The browser requests
   one original MP4 per run and uses HTTP byte ranges to seek.
3. The isolated publisher starts setup alongside packaging. It requires a
   successful preparation job and one verified archive for the current
   repository, commit, run and attempt before any writes. It verifies the storage metadata and checksum of
   every reused object before creating missing keys. Its previous index is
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
5. The anonymous homepage has a one-day Cloudflare lifetime when the request
   omits `Origin`. Browsers must revalidate. Cloudflare includes `Origin` in
   the cache key, so a URL-only purge can miss those variants. Requests with
   any `Origin` receive `CDN-Cache-Control: no-store` on the homepage. This
   leaves immutable R2 assets cacheable for one year, including CORS requests.
   The preflight checks the live policy and warms the previous
   release. After alias confirmation the isolated purge targets only
   `https://demolab.tsilva.eu/`. Live checks require matching-location
   replacement before expiry, bypasses for excluded requests, the new
   release marker and successful responses for the matching bundles.
   Mixed-case HTTP/1.1 requests also have to bypass the cache. A persistent
   connection provides a second way to observe the same location across
   promotion. The browser must still see the current release as a cache hit.
   Detail pages bypass HTML caching. Lighthouse and daily cache checks run
   independently of production delivery.

After changing homepage cache headers, compare the live release marker on
two ordinary GETs and two GETs with `Origin: https://demolab.tsilva.eu`.
Repeat with `Origin: null`. Expect a warm HIT only on the ordinary request.
All responses must identify the promoted release. Check the original URL
without query parameters so the test exercises the actual cache keys.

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
