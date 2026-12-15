const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {stats, chart, ytURL, clock} = require('../site/app.js');
const catalog = require('../dist/catalog.json').map(stats);
const run = id => catalog.find(d => d.id === id);

test('all source downloads exist and every run has a finite chart', () => {
  for (const d of catalog) {
    assert.ok(fs.statSync('dist/sources/' + d.id + '.zip').size > 100);
    assert.ok(d.tokens > 0 && d.cost > 0 && d.tokens === d.cached + d.fresh + d.output);
    for (const key of ['cost','tokens']) assert.doesNotMatch(chart(d,key),/NaN|Infinity/);
    if (d.youtubeId) assert.ok(ytURL(d.youtubeId));
  }
});
test('session totals reconcile with the DeepSeek export', () => {
  const d = run('singularity-deepseek');
  assert.equal(d.count, 193);
  assert.equal(d.tokens, 42607733);
  assert.equal(d.reasoning, 226448);
  assert.ok(Math.abs(d.cost - 0.47999371818) < 1e-10);
});
test('the Mac original and Amiga port have different provenance', () => {
  const mac=run('syzygy'), port=run('syzygy-a1200');
  assert.equal(mac.tokens,1190043);
  assert.equal(mac.count,26);
  assert.equal(clock(mac.seconds),'8:42');
  assert.ok(Math.abs(mac.cost-1.5662512)<1e-7);
  assert.equal(port.bytes,62992);
  assert.equal(port.count,79);
  assert.notEqual(port.sha256,mac.sha256);
});
test('only video IDs can be embedded', () => {
  assert.equal(ytURL('hmYiEN690I0'),'https://www.youtube-nocookie.com/embed/hmYiEN690I0?autoplay=1');
  for (const invalid of [null,'','https://youtube.com','a?b=1','../bad-path']) assert.equal(ytURL(invalid),null);
});
test('the public data contains no private session identifiers or machine paths', () => {
  assert.doesNotMatch(JSON.stringify(catalog),/thread_id|turn_id|session_id|\/Users\/|\.codex|@gmail\.com/i);
});
