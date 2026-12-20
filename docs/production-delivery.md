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
   The cache probe waits up to 30 minutes for the matching promotion and
   purge. Its 38-minute job limit also covers setup and replacement checks.
   The separate browser job starts after the purge succeeds and independently
   verifies the release evidence before checking the page and its assets.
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

## Early Hints

Keep the public asset origin in the HTML response’s preconnect `Link` header.
Cloudflare can send it in an HTTP 103 response while the page loads. A cached
response may arrive first.

## Browser telemetry

The gallery and each demo page load the same content-addressed `app.js` on the
public CDN. The build includes telemetry in that registered entry. The gallery's GA4 web tag is public Config
in `site/telemetry.js`. It loads only on the canonical HTTPS origin after the
visitor opts in. The footer control revokes the choice. Each full page load
uses the Google tag's initial configuration to send one view for the canonical
URL without query parameters, fragments or referrer. Do not send a second
manual page view. When testing with consent, check the collection requests
after at least ten seconds on both the gallery and a demo page. Keep enhanced
measurement off for this stream. Both integrations respect Do Not Track and
Global Privacy Control.

The Sentry browser DSN is public Config in `tools/monitoring.mjs` for the
DemoLab project. Both GitHub Actions packaging jobs use the same locked
dependencies, bundle the browser SDK with the exact commit as its release
and prepend it to the app before hashing the public files. The browser
reports production errors without request details, user data or breadcrumbs.
No Sentry upload token is needed. Keep both public settings separate from
private configuration. Verify that both manifests match and check ingestion
on the production host after promotion.

Run `npm ci --ignore-scripts`, `npm test` and
`python3 -B -m unittest discover -s tests -p test_gallery_release.py` to
exercise consent, the SDK with synthetic settings and immutable publication.
