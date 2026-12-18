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
5. Cloudflare's native Anonymous public pages rule caches the homepage
   and generated demo pages for up to 24 hours. Browsers must revalidate.
   The gallery packager sets the Cloudflare lifetime only on the exact
   canonical demo paths in the catalog. Keep the rule's origin opt-in
   requirement so other paths, redirects and errors stay uncached.
   Only anonymous HTTPS GET and HEAD requests qualify. Queries, cookies,
   authorization, ranges and framework variants bypass the cache. Demo
   paths also exclude Origin and forwarding override headers. Anonymous
   GET requests with `Sec-Purpose: prefetch` can reuse warm HTML. A legacy
   `Purpose` header alone still bypasses the demo page cache. Cloudflare
   can refuse a cold prefetch with HTTP 503 without contacting the origin.
   The homepage sends `CDN-Cache-Control: no-store` for any Origin value.
6. The preflight checks the live policy and warms the previous release.
   After alias confirmation the isolated workflow purges the hostname
   `demolab.tsilva.eu` on every promotion, including recovery releases.
   This clears all page paths and Origin variants together. The separate
   `assets-demolab.tsilva.eu` hostname retains its one-year immutable
   cache entries. Keep the purge workflow pinned to the exact revision
   authorized by the OIDC trust when updating the cache verifier.
7. Live checks prefer a homepage hit at the original edge before expiry.
   If routing changes completely, both browser contexts must see the
   promoted release in two consecutive rounds before expiry. This verifies
   freshness at the new edge without claiming eviction at the old one.
   A stale response blocks that fallback. Matching bundles remain mandatory.
   Deployment and daily checks compare the homepage inventory with the
   public catalog, warm every demo page and require a native
   `CF-Cache-Status: HIT`, the active release, manifest, canonical link
   and browser revalidation. They also probe representative bypasses.
   Run `python3 -B .github/scripts/verify_pages.py` for the public demo check.

After changing homepage cache headers, compare the live release marker on
two ordinary GETs and two GETs with `Origin: https://demolab.tsilva.eu`.
Repeat with `Origin: null`. Expect a warm HIT only on the ordinary request.
All responses must identify the promoted release. Check the original URL
without query parameters so the test exercises the actual cache keys.

## Access and recovery

The pinned broker reads `VERCEL_TOKEN` through GitHub OIDC from the isolated
`demolab-vercel-broker` Infisical project (`prod`, root). Only the broker
can stage or promote a deployment. The static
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

## Early Hints and cache warming

Keep the public asset origin in the HTML response’s preconnect `Link` header.
Cloudflare can send it in an HTTP 103 response while the page loads. A warm
response may arrive first.

The separate **Warm public HTML** workflow checks the exact promotion and purge
before warming the homepage and all published demo pages in the release catalog.
The existing catalog and manifest checks remain required. It verifies HTML cache
hits and the expected release. A failure is reported separately from delivery.
Other Cloudflare locations may still be cold.
