// One public release pointer, already cached and purged by the delivery workflow.
const site = 'https://demolab.tsilva.eu';
const lifetime = 86400;
const bypass = [
  'authorization', 'cookie', 'origin', 'range', 'rsc', 'next-router-prefetch',
  'next-router-state-tree', 'next-url', 'purpose', 'sec-purpose', 'x-middleware-prefetch',
  'x-http-method-override', 'x-http-method', 'x-method-override', 'x-forwarded-host',
  'x-host', 'x-original-url', 'x-rewrite-url', 'forwarded'
];

function publicHTML(response) {
  const h = response.headers;
  return response.status === 200 && /^text\/html\b/i.test(h.get('content-type')) &&
    /(?:^|,)\s*public(?:,|$)/i.test(h.get('cache-control')) &&
    !h.has('set-cookie') && !h.has('cf-mitigated') && !h.has('content-range') &&
    (!h.has('vary') || /^accept-encoding$/i.test(h.get('vary'))) &&
    !['cache-control','cdn-cache-control','cloudflare-cdn-cache-control'].some(key =>
      /private|no-store|no-cache/i.test(h.get(key) || ''));
}

function serve(response, method, status) {
  const headers = new Headers(response.headers);
  headers.set('Cache-Control', 'public, max-age=0, must-revalidate');
  headers.set('X-DemoLab-Cache', status);
  return new Response(method === 'HEAD' ? null : response.body, {headers});
}

async function lookup(url, method, context) {
  // Never send client headers to the release lookup or to a cache fill.
  const home = await fetch(site + '/', {redirect:'manual'});
  if (!publicHTML(home)) return;
  const html = await home.text();
  const release = html.match(/<html data-dpl-id="(gha-[1-9]\d*-[1-9]\d*)"/)?.[1];
  const paths = html.match(/<meta name="demo-paths" content="([^"]+)">/)?.[1];
  if (!release || !paths?.split(' ').includes(url.pathname)) return;

  const key = new Request(url.href + '?__demolab_page=' + release, {cf:{cacheEverything:true}});
  const hit = await caches.default.match(key);
  if (hit) return serve(hit, method, 'HIT');

  const page = await fetch(url.href, {redirect:'manual'});
  if (!publicHTML(page)) return;
  const body = await page.text();
  // During promotion the HTML at the origin may already belong to the next release.
  if (!body.includes('<html data-dpl-id="' + release + '"') ||
      !body.includes('<link rel="canonical" href="' + url.href + '">')) return;

  const headers = new Headers(page.headers);
  for (const name of ['age','cf-cache-status','cf-ray','content-encoding','content-length',
    'transfer-encoding','cdn-cache-control','cloudflare-cdn-cache-control','date']) headers.delete(name);
  headers.set('Cache-Control', 'public, max-age=' + lifetime);
  const stored = new Response(body, {headers});
  context.waitUntil(caches.default.put(key, stored.clone()));
  return serve(stored, method, 'MISS');
}

export default {
  async fetch(request, env, context) {
    const url = new URL(request.url);
    if (url.hostname !== 'demolab.tsilva.eu') return new Response(null, {status:404});
    if (url.origin === site && ['GET','HEAD'].includes(request.method) &&
        /^\/[a-z0-9-]+(?:\/[a-z0-9-]+){1,2}$/.test(url.pathname) &&
        url.href === site + url.pathname && !bypass.some(name => request.headers.has(name))) {
      try {
        const response = await lookup(url, request.method, context);
        if (response) return response;
      } catch {
        // A cache failure must leave the ordinary page available.
      }
    }
    return fetch(request);
  }
};
