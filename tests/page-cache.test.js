const test = require('node:test');
const assert = require('node:assert/strict');
const routes = require('../dist/catalog.json').map(record => record.path);
const site = 'https://demolab.tsilva.eu';

async function fixture(t) {
  const {default: worker} = await import('../tools/page-cache.mjs');
  const pages = new Map(), pending = [], requests = [];
  const state = {release:'gha-1-1', paths:routes, headers:{}, status:200};
  const realFetch = global.fetch, realCaches = global.caches;
  t.after(() => {global.fetch = realFetch; global.caches = realCaches;});
  global.caches = {default:{
    async match(key) {return pages.get(key.url)?.clone();},
    async put(key, value) {pages.set(key.url, value);}
  }};
  global.fetch = async input => {
    requests.push(input);
    if (input instanceof Request) return new Response('pass');
    const home = input === site+'/';
    const version = home ? state.release : state.pageRelease || state.release;
    const body = '<html data-dpl-id="'+version+'" lang="en">' + (home ?
      '<meta name="demo-paths" content="'+state.paths.join(' ')+'">' :
      '<link rel="canonical" href="'+(state.canonical || input)+'">');
    return new Response(body, {status:home?200:state.status,headers:{
      'content-type':'text/html; charset=utf-8','cache-control':'public, max-age=0, must-revalidate',
      ...home?{}:state.headers
    }});
  };
  async function visit(path, options) {
    const response = await worker.fetch(new Request(site+path, options), {}, {waitUntil:p=>pending.push(p)});
    await Promise.all(pending.splice(0));
    return response;
  }
  return {state, pages, visit, requests};
}

test('every published path gets its own daily edge entry and browsers revalidate', async t => {
  const {visit,pages,requests} = await fixture(t);
  for (const path of routes) {
    const response = await visit(path);
    assert.equal(response.headers.get('x-demolab-cache'),'MISS');
    assert.equal((await visit(path)).headers.get('x-demolab-cache'),'HIT');
    const head = await visit(path,{method:'HEAD'});
    assert.equal(head.headers.get('x-demolab-cache'),'HIT');
    assert.equal(head.headers.get('cache-control'),'public, max-age=0, must-revalidate');
    assert.equal(await head.text(),'');
    assert.equal(requests.filter(url => url === site+path).length,1);
  }
  assert.equal(pages.size,routes.length);
  for (const response of pages.values()) assert.equal(response.headers.get('cache-control'),'public, max-age=86400');
});

test('the homepage release switches generations on deployment and rollback', async t => {
  const {visit,state} = await fixture(t);
  const path = routes[0];
  await visit(path);
  state.release = 'gha-2-1';
  const next = await visit(path);
  assert.equal(next.headers.get('x-demolab-cache'),'MISS');
  assert.match(await next.text(),/gha-2-1/);
  state.release = 'gha-1-1';
  assert.match(await (await visit(path)).text(),/gha-1-1/);
  state.paths = [];
  assert.equal(await (await visit(path)).text(),'pass');
});

test('query, personalized, framework, range and unlisted requests pass through unmodified', async t => {
  const {visit,requests} = await fixture(t);
  const path = routes[0];
  await visit(path);
  for (const header of ['Authorization','Cookie','Origin','Range','RSC','Next-Router-Prefetch','Sec-Purpose','X-Forwarded-Host']) {
    assert.equal(await (await visit(path,{headers:{[header]:'fixture'}})).text(),'pass');
    assert.equal(requests.at(-1).headers.get(header),'fixture');
  }
  for (const other of ['/', '/catalog.json','/unknown/run',path+'?v=1',path+'/']) {
    assert.equal(await (await visit(other)).text(),'pass');
  }
  assert.equal(await (await visit(path,{method:'POST'})).text(),'pass');
});

test('failed, mixed, redirected or private fills never seed the next request', async t => {
  const {visit,state,pages} = await fixture(t);
  const initial = {...state};
  for (const patch of [{status:404},{status:302},{pageRelease:'gha-8-1'},{canonical:site+'/wrong'},
    ...[{'cache-control':'private'}, {'cdn-cache-control':'no-store'}, {'set-cookie':'a=b'},
        {'cf-mitigated':'challenge'}, {vary:'Cookie'}, {'content-type':'text/plain'}].map(headers=>({headers}))]) {
    Object.assign(state,initial,{pageRelease:null,canonical:null},patch);
    assert.equal(await (await visit(routes[0])).text(),'pass');
    assert.equal(pages.size,0);
  }
  global.caches.default.match=async()=>{throw new Error('unavailable')};
  assert.equal(await (await visit(routes[0])).text(),'pass');
});
