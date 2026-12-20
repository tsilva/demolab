const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const source = fs.readFileSync('site/telemetry.js', 'utf8');
const origin = 'https://demolab.tsilva.eu';
const canonical = origin + '/demo/mac';

function open({host = origin, navigator = {}, storage = new Map(), blocked = false} = {}) {
  const scripts = [];
  const control = {
    hidden: true,
    addEventListener(_, click) { this.click = click; },
    setAttribute(name, value) { this[name] = value; }
  };
  const window = {};
  vm.runInNewContext(source, {
    navigator, window, location: {origin: host, search: '?secret=1', hash: '#watch'},
    document: {
      title: 'DemoLab',
      querySelector: name => name === '#analytics' ? control : {href: canonical},
      createElement: () => ({}), head: {append: script => scripts.push(script)}
    },
    localStorage: {
      getItem(key) { if (blocked) throw Error(); return storage.get(key); },
      setItem(key, value) { if (blocked) throw Error(); storage.set(key, value); },
      removeItem(key) { if (blocked) throw Error(); storage.delete(key); }
    }
  });
  return {control, scripts, window};
}

test('no tag on previews, local copies, or visits with privacy signals', () => {
  for (const options of [{host:'null'}, {host:'https://demo.vercel.app'},
    {navigator:{globalPrivacyControl:true}}, {navigator:{doNotTrack:'1'}}]) {
    const page = open(options);
    assert.ok(page.control.hidden);
    assert.equal(page.window.dataLayer, undefined);
    assert.equal(page.scripts.length, 0);
  }
});

test('opt-in queues one canonical view, and withdrawal disables this and future pages', () => {
  const storage = new Map();
  const {scripts, control, window} = open({storage});
  assert.equal(scripts.length, 0);
  assert.equal(window.dataLayer, undefined);
  control.click();
  const tag = new URL(scripts[0].src);
  assert.equal(tag.origin, 'https://www.googletagmanager.com');
  assert.equal(tag.pathname, '/gtag/js');
  const disabled = 'ga-disable-' + tag.searchParams.get('id');
  assert.equal(window[disabled], false);
  function verifySingleView(layer) {
    const configs = layer.filter(args => args[0] === 'config');
    assert.equal(configs.length, 1);
    const [, stream, options] = configs[0];
    assert.equal(stream, tag.searchParams.get('id'));
    assert.equal(options.send_page_view, true);
    assert.equal(options.page_location, canonical);
    assert.equal(options.page_referrer, '');
    assert.equal(options.allow_google_signals, false);
    assert.equal(options.allow_ad_personalization_signals, false);
    assert.equal(layer.some(args => args[0] === 'event' && args[1] === 'page_view'), false);
  }
  verifySingleView(window.dataLayer);
  const next = open({storage});
  assert.equal(next.scripts.length, 1);
  verifySingleView(next.window.dataLayer);
  control.click();
  assert.equal(window[disabled], true);
  assert.equal(window.dataLayer.at(-1)[2].analytics_storage, 'denied');
  assert.equal(open({storage}).scripts.length, 0);
  control.click();
  assert.equal(scripts.length, 1);
  verifySingleView(window.dataLayer);
});

test('storage failure keeps analytics off until a per-page opt-in', () => {
  const page = open({blocked:true});
  assert.equal(page.scripts.length, 0);
  page.control.click();
  assert.equal(page.scripts.length, 1);
  page.control.click();
  assert.equal(page.control['aria-pressed'], 'false');
});

test('monitoring rejects malformed settings and bundles deterministically without making requests', async () => {
  const {monitoring} = await import('../tools/monitoring.mjs');
  const revision = 'a'.repeat(40);
  const fixture = 'https://' + '0'.repeat(32) + '@o0.ingest.de.sentry.io/0';
  await assert.rejects(monitoring('invalid',revision), /Invalid public/);
  await assert.rejects(monitoring(fixture,'bad'), /Invalid public/);
  const script = await monitoring(fixture,revision);
  assert.ok(script.includes(revision) && script.includes(fixture));
  assert.ok(script === await monitoring(fixture,revision));
  vm.runInNewContext(script,{location:{origin:'https://preview.example'}});
});

test('CSP permits the tag and collectors without allowing arbitrary scripts', () => {
  const policy = require('../vercel.json').headers.flatMap(rule => rule.headers)
    .find(header => header.key === 'Content-Security-Policy').value;
  const scripts = policy.split('; ').find(item => item.startsWith('script-src'));
  assert.ok(scripts.includes('https://www.googletagmanager.com/gtag/js'));
  assert.doesNotMatch(scripts, /unsafe-inline|unsafe-eval|\*/);
  assert.ok(policy.includes('https://*.google-analytics.com'));
  assert.ok(policy.includes('https://*.ingest.de.sentry.io'));
});

test('the immutable app includes telemetry without adding an unregistered entry', () => {
  const script = fs.readFileSync('dist/app.js', 'utf8');
  assert.ok(script.includes(source));
  assert.ok(script.endsWith(fs.readFileSync('site/app.js', 'utf8')));
  assert.deepEqual(fs.readdirSync('dist').filter(name => name.endsWith('.js')).sort(),
    ['app.js', 'catalog.js', 'hero.js']);
  assert.ok(fs.readFileSync('dist/index.html','utf8').includes('id="analytics"'));
});
