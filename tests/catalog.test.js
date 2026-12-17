const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {createHash} = require('node:crypto');
const {ports, runLink, stats, chart, ytURL, clock, sourceActions, platformLabel, comparisonRows, comparisonFor, searchRows, archiveSections} = require('../site/app.js');
const catalog = require('../dist/catalog.json').map(stats);
const run = id => catalog.find(d => d.id === id);

test('all source downloads exist and every run has a finite chart', () => {
  for (const d of catalog) {
    assert.ok(fs.statSync('dist/sources/' + d.id + '.zip').size > 100);
    assert.ok(d.tokens > 0 && d.cost > 0 && d.tokens === d.cached + d.fresh + d.output);
    for (const key of ['cost','tokens']) assert.doesNotMatch(chart(d,key),/NaN|Infinity/);
    assert.ok(ytURL(d.youtubeId));
  }
});
test('source links use the exact demo folder even when titles repeat', () => {
  for (const d of catalog) {
    const links = sourceActions(d);
    const theme = d.group === 'Porto' ? 'gunas-da-ribeira' : 'open-theme';
    assert.equal(d.sourcePath, 'demos/' + theme + '/' + d.id);
    assert.ok(fs.statSync(d.sourcePath).isDirectory());
    assert.ok(links.includes('href="https://github.com/tsilva/demolab/tree/main/' + d.sourcePath + '"'));
    assert.ok(links.includes('href="/sources/' + d.id + '.zip" download'));
  }
});
test('README indexes the same sources and run data in gallery order', () => {
  const readme = fs.readFileSync('README.md', 'utf8');
  const sections = archiveSections(catalog, '');
  const rows = readme.split('\n').filter(line => line.startsWith('| ') && line.includes('](demos/'));
  const runs = sections.flatMap(section => section.rows);
  assert.equal(rows.length, runs.length);
  for (const [i, d] of runs.entries()) {
    assert.ok(rows[i].includes('](' + d.sourcePath + ')'));
    assert.ok(rows[i].includes('](data/' + d.id + '.json)'));
    assert.ok(rows[i].includes('](https://youtu.be/' + d.youtubeId + ')'), d.id);
    assert.ok(rows[i].includes(d.released));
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
  assert.equal(ytURL('hmYiEN690I0'),'https://www.youtube-nocookie.com/embed/hmYiEN690I0?autoplay=1&playsinline=1&fs=0');
  for (const invalid of [null,'','https://youtube.com','a?b=1','../bad-path']) assert.equal(ytURL(invalid),null);
});
test('the public data contains no private session identifiers or machine paths', () => {
  assert.doesNotMatch(JSON.stringify(catalog),/thread_id|turn_id|session_id|\/Users\/|\.codex|@gmail\.com/i);
});

test('comparison links group matching prompts and isolate shared titles', () => {
  const mac = catalog.filter(d => d.platform === 'Mac');
  for (const [id,size] of [['open',8],['porto',4],['lacuna',2],['singularity',2]]) {
    const rows = comparisonRows(mac,id);
    assert.equal(rows.length,size);
    assert.equal(comparisonFor(rows)[0],id);
    assert.equal(new Set(rows.map(d => d.modelId)).size,size);
    assert.ok(rows.every(d => d.prompt === rows[0].prompt && d.platform === 'Mac'));
    if (size === 2) assert.ok(rows.every(d => d.title.toLowerCase() === id));
  }
  assert.equal(comparisonRows(catalog,'all').length,catalog.length);
});

test('release chronology uses the exact model variant independently of build date', () => {
  const rows = comparisonRows(catalog,'open');
  assert.equal(rows[0].id,'singularity-deepseek');
  assert.equal(rows.at(-1).released,'2026-09-04');
  assert.ok(rows.every((d,i) => !i || d.released <= rows[i-1].released));
  assert.deepEqual(comparisonRows(catalog,'porto','released',true).map(d => d.released),
    ['2026-09-22','2026-09-29','2026-11-17','2026-12-11']);
  assert.equal(comparisonRows(catalog,'porto','cost',true)[0].cost,
    Math.min(...catalog.filter(d => d.group === 'Porto').map(d => d.cost)));
});

test('the gallery requests the current scripts and styles even after a cached visit', () => {
  const html = fs.readFileSync('dist/index.html','utf8');
  for (const asset of ['style.css','catalog.js','hero.js','app.js']) {
    const version = createHash('sha256').update(fs.readFileSync('dist/' + asset)).digest('hex').slice(0,16);
    assert.ok(html.includes('"' + asset + '?v=' + version + '"'));
  }
});

test('harness versions reflect each build, including the later ports', () => {
  for (const d of catalog) {
    if (d.id === 'singularity-deepseek') {
      assert.equal(d.harness,'OpenCode');
      assert.equal(d.harnessVersion,'2.5.1');
    } else {
      assert.equal(d.harness,'Codex Desktop');
      assert.equal(d.harnessVersion,d.portOf === 'syzygy' ? '26.1212.21740' : '26.1209.22210');
    }
  }
});

test('gallery search respects the active comparison and release order', () => {
  const all = comparisonRows(catalog,'all');
  assert.equal(searchRows(all,'').length,21);
  assert.equal(searchRows(all,' codex desktop ').length,20);
  assert.equal(searchRows(all,'26.1212.21740')[0].id,'syzygy-a1200');
  assert.equal(searchRows(comparisonRows(catalog,'porto'),'OpenCode').length,0);
  assert.equal(searchRows(comparisonRows(catalog,'singularity'),'OpenCode')[0].id,'singularity-deepseek');
  assert.deepEqual(searchRows(comparisonRows(catalog,'porto'),'Sol').map(d => d.id),
    ['gunas-sol-62','ribeira64','gunas-sol-60']);
});

test('gallery sections show each run once and sort within themes', () => {
  const sections = archiveSections(catalog,'');
  assert.deepEqual(sections.map(s => [s.id,s.rows.length]),[['open',17],['porto',4]]);
  assert.deepEqual(sections.flatMap(s => s.rows.map(d => d.id)).sort(),catalog.map(d => d.id).sort());
  for (const {rows} of sections) assert.ok(rows.every((d,i) => !i || d.released <= rows[i-1].released));
  assert.deepEqual(archiveSections(catalog,'Syzygy').map(s => s.id),['open']);
  assert.deepEqual(archiveSections(catalog,'LACUNA')[0].rows.map(d => d.title),['LACUNA','LACUNA']);
  assert.equal(archiveSections(catalog,'OpenCode')[0].rows.length,1);
  assert.deepEqual(archiveSections(catalog,'missing demo'),[]);
});

test('target platform is independent of theme and the port links to the original', () => {
  const [section] = archiveSections(catalog,'Amiga 1200');
  assert.equal(section.id,'open');
  assert.deepEqual(section.rows.map(d => d.id),['syzygy-a1200','tidal']);
  assert.equal(run('syzygy-a1200').portOf,'syzygy');
  assert.equal(run('syzygy-a1200').group,run('syzygy').group);
  assert.equal(searchRows(catalog,'Apple silicon').length,12);
  assert.deepEqual(comparisonRows(catalog,'open','platform',true).slice(0,2),section.rows);
  assert.deepEqual(comparisonRows(catalog,'open','platform',false).slice(-2),section.rows);
});

test('archive platform icons preserve the visible labels and fall back to escaped text', () => {
  for (const [id,label] of [['syzygy','Apple Silicon'],['syzygy-a1200','Amiga 1200'],['syzygy-zx48k','ZX Spectrum 48K'],['syzygy-ps1','PlayStation'],['syzygy-atari2600','Atari 2600'],
    ['syzygy-game-boy','Game Boy'],['syzygy-ibm-pc-cga','IBM PC CGA'],['syzygy-nes','NES'],['syzygy-vectrex','Vectrex']]) {
    const html = platformLabel(run(id));
    assert.match(html, /<svg aria-hidden="true"/);
    assert.equal(html.replace(/<[^>]+>/g,''),label);
  }
  assert.equal(platformLabel({platform:'A&B'}),'A&amp;B');
});

test('the README and header point to the same YouTube playlist', () => {
  const header = fs.readFileSync('dist/index.html','utf8');
  const playlist = header.match(/href="(https:\/\/www\.youtube\.com\/playlist\?list=[\w-]+)"/);
  assert.ok(playlist);
  assert.ok(fs.readFileSync('README.md','utf8').includes('](' + playlist[1] + ')'));
});

test('the wordmark and all demo titles have display lettering with a plain text fallback', () => {
  const {lettering} = require('../site/hero.js');
  for (const title of ['DemoLab', ...catalog.map(d => d.title)]) {
    const letters = lettering(title);
    assert.ok(letters.width > 0);
    assert.equal(letters.paths.match(/<path /g).length,title.replaceAll(" ", "").length);
  }
  assert.equal(lettering('New title!'),null);
});

test('featured artwork avoids inline styles blocked by the production CSP', () => {
  assert.doesNotMatch(fs.readFileSync('dist/hero.js','utf8'), /\sstyle\s*=/i);
});

test('every featured demo has a versioned poster and fast-start silent clip', () => {
  const {featuredIds} = require('../site/hero.js');
  const ids = [...featuredIds];
  assert.ok(ids.length > 0);
  assert.deepEqual(catalog.filter(d => d.preview).map(d => d.id).sort(), ids.sort());
  for (const id of ids) {
    for (const ext of ['jpg','mp4']) {
      const file = fs.readFileSync('site/hero/' + id + '.' + ext);
      const version = createHash('sha256').update(file).digest('hex').slice(0,16);
      const path = run(id).preview[ext];
      assert.equal(path, 'hero/' + id + '.' + version + '.' + ext);
      assert.deepEqual(fs.readFileSync('dist/' + path), file);
      if (ext === 'jpg') {
        assert.equal(file.readUInt16BE(), 0xffd8);
      } else {
        assert.equal(file.toString('ascii',4,8), 'ftyp');
        const metadata = file.indexOf('moov');
        const frames = file.indexOf('mdat');
        assert.ok(metadata > 0 && metadata < frames);
        const tracks = file.subarray(metadata,frames);
        assert.ok(tracks.includes('vide') && !tracks.includes('soun'));
      }
    }
  }
});

test('every run includes a full fast-start recording and its YouTube link', () => {
  assert.equal(new Set(catalog.map(d => d.recordingSha256)).size, catalog.length);
  for (const d of catalog) {
    assert.equal(d.recording, 'hero/' + d.id + '.full.mp4');
    const file = fs.readFileSync('dist/' + d.recording);
    assert.equal(createHash('sha256').update(file).digest('hex'), d.recordingSha256);
    assert.equal(file.toString('ascii',4,8), 'ftyp');
    const metadata = file.indexOf('moov'), frames = file.indexOf('mdat');
    assert.ok(metadata > 0 && metadata < frames);
    const tracks = file.subarray(metadata,frames);
    assert.ok(tracks.includes('avc1'), d.id);
    assert.equal(tracks.includes('mp4a'), d.audio !== 'Silent', d.id);
    // Movie header version 0 uses 32-bit times, version 1 uses 64-bit times.
    const header = tracks.indexOf('mvhd');
    assert.ok(header > 0, d.id);
    const long = tracks[header+4] === 1;
    const scale = tracks.readUInt32BE(header + (long ? 24 : 16));
    const duration = long ? Number(tracks.readBigUInt64BE(header+28)) : tracks.readUInt32BE(header+20);
    assert.ok(Math.abs(duration / scale - d.duration) < 0.1, d.id);
    assert.ok(ytURL(d.youtubeId));
  }
});

test('the Spectrum tape loads the catalogued executable under the original theme', () => {
  const d = run('syzygy-zx48k');
  assert.equal(d.portOf, 'syzygy');
  assert.equal(d.group, run(d.portOf).group);
  assert.deepEqual(searchRows(catalog, 'Spectrum'), [d]);
  const path = '/downloads/' + d.id + '.tap';
  const tape = fs.readFileSync('dist' + path);
  assert.equal(createHash('sha256').update(tape).digest('hex'), d.tapeSha256);
  const blocks = [];
  for (let offset = 0; offset < tape.length;) {
    const length = tape.readUInt16LE(offset);
    const block = tape.subarray(offset + 2, offset + 2 + length);
    assert.equal(block.length, length);
    assert.equal(block.reduce((a,b) => a ^ b, 0), 0);
    blocks.push(block);
    offset += 2 + length;
  }
  assert.equal(blocks.length, 4);
  assert.equal(blocks[2][1], 3);
  assert.equal(blocks[2].readUInt16LE(12), d.bytes);
  const code = blocks[3].subarray(1, -1);
  assert.equal(code.length, 39936);
  assert.equal(createHash('sha256').update(code).digest('hex'), d.sha256);
});

test('every demo URL has a static entry page, canonical URL and sitemap entry', () => {
  const sitemap = fs.readFileSync('dist/sitemap.xml','utf8');
  assert.equal(new Set(catalog.map(d => d.path)).size, catalog.length);
  for (const d of catalog) {
    const html = fs.readFileSync('dist' + d.path + '.html','utf8');
    const url = 'https://demolab.tsilva.eu' + d.path;
    assert.ok(html.includes('<body data-run="' + d.id + '">'));
    assert.ok(html.includes('rel="canonical" href="' + url + '"'));
    if (d.platform === 'Mac') assert.match(html, /<title>[^<]+ · Apple Silicon · /);
    assert.ok(sitemap.includes('<loc>' + url + '</loc>'));
    assert.match(html, /src="\/catalog\.js\?v=[0-9a-f]+"/);
    assert.equal(runLink(d), d.path);
    assert.equal(runLink(d, true), d.path + '#watch');
  }
  assert.equal(require('../vercel.json').cleanUrls, true);
});

test('Ports shows the whole family by hardware launch, marking the original and current version separately', () => {
  const syzygy = searchRows(catalog, 'Syzygy');
  assert.deepEqual(syzygy.map(d => d.path).sort(),
    ['/syzygy/amiga-1200','/syzygy/apple-silicon','/syzygy/atari-2600','/syzygy/game-boy',
      '/syzygy/ibm-pc-cga','/syzygy/nes','/syzygy/playstation','/syzygy/vectrex','/syzygy/zx-spectrum-48k']);
  const targets = [run('syzygy'),run('syzygy-ps1'),run('syzygy-a1200'),run('syzygy-game-boy'),run('syzygy-nes'),
    run('syzygy-vectrex'),run('syzygy-zx48k'),run('syzygy-ibm-pc-cga'),run('syzygy-atari2600')];
  for (const d of syzygy) {
    const html = ports([...catalog].reverse(),d);
    const rows = [...html.matchAll(/<li>(.*?)<\/li>/g)].map(m => m[1]);
    assert.equal(rows.length,targets.length);
    assert.deepEqual(rows.map(row => row.match(/<time>(\d+)<\/time>/)[1]),['2020','1994','1992','1989','1985','1982','1982','1981','1977']);
    rows.forEach((row,i) => {
      const r = targets[i];
      assert.ok(row.includes(platformLabel(r)));
      assert.equal(row.includes('Original'),r.id === 'syzygy');
      assert.equal(row.includes('aria-current="page"'),r.id === d.id);
      if (r.id === d.id) assert.doesNotMatch(row,/href=/);
      else assert.ok(row.includes('href="' + r.path + '"'));
    });
  }
  for (const d of catalog.filter(d => !syzygy.includes(d))) assert.equal(ports(catalog,d),'');
});

test('an older original keeps its badge below a newer port', () => {
  const source = {id:'source',platform:'Amiga 1200',path:'/source'};
  const port = {id:'port',platform:'Mac',path:'/port',portOf:source.id};
  const html = ports([source,port],port);
  assert.match(html,/Apple Silicon.*<\/li><li>.*Amiga 1200.*Original/);
});

test('Gunas and other shared titles distinguish models on the same platform', () => {
  const gunas = comparisonRows(catalog,'porto');
  assert.ok(gunas.every(d => d.title === 'Gunas'));
  assert.deepEqual(gunas.map(d => d.path),['gpt-6-3-astra','gpt-6-2-sol','gpt-6-1-sol','gpt-6-sol']
    .map(model => '/gunas/apple-silicon/' + model));
  assert.equal(run('lacuna-sol').path,'/lacuna/apple-silicon/gpt-6-1-sol');
  assert.equal(run('singularity-deepseek').path,'/singularity/apple-silicon/deepseek-4-1-flash-1214');
});

test('every port and each Amiga run offers a primary playable download', () => {
  const formats = {
    'Amiga 1200': ['adf','ADF'], 'Atari 2600': ['bin','ROM'], 'PlayStation': ['chd','CHD'],
    'Game Boy': ['gb','GB ROM'], 'IBM PC CGA': ['com','COM'], 'NES': ['nes','NES'], 'Vectrex': ['vec','VEC'], 'ZX Spectrum 48K': ['z80','Z80']
  };
  for (const d of catalog.filter(d => d.portOf || d.platform === 'Amiga 1200')) {
    const {extension, format} = d.download;
    if (formats[d.platform]) assert.deepEqual([extension, format], formats[d.platform]);
    const path = '/downloads/' + d.id + '.' + extension;
    const html = sourceActions(d);
    assert.ok(html.includes('<a class="button" href="' + path + '" download'));
    assert.ok(html.includes('Download ' + format));
    assert.equal(createHash('sha256').update(fs.readFileSync('dist' + path)).digest('hex'), d.download.sha256);
  }
  assert.ok(fs.existsSync('dist/downloads/syzygy-ps1.zip'));
});

test('Syzygy is a monochrome Game Boy cartridge with valid header and ROM checksums', () => {
  const rom = fs.readFileSync('dist/downloads/syzygy-game-boy.gb');
  assert.equal(rom.length, 65536);
  assert.equal(rom.toString('ascii', 0x134, 0x13a), 'SYZYGY');
  assert.equal(rom[0x143], 0);
  assert.deepEqual([...rom.subarray(0x147, 0x14a)], [1, 1, 0]); // MBC1, four banks, no RAM
  const header = rom.subarray(0x134, 0x14d).reduce((sum, byte) => sum - byte - 1, 0);
  assert.equal(rom[0x14d], header & 255);
  const total = rom.reduce((sum, byte) => sum + byte, 0) - rom[0x14e] - rom[0x14f];
  assert.equal(rom.readUInt16BE(0x14e), total & 65535);
});

test('the Apple Silicon original offers a distinct playable app ZIP', () => {
  const d = run('syzygy');
  const path = '/downloads/syzygy.app.zip';
  const html = sourceActions(d);
  assert.equal(d.download.extension, 'app.zip');
  assert.ok(html.includes('<a class="button" href="' + path + '" download'));
  assert.ok(html.includes('Download macOS App'));
  assert.ok(html.includes('href="/sources/syzygy.zip" download'));
  assert.equal(createHash('sha256').update(fs.readFileSync('dist' + path)).digest('hex'), d.download.sha256);
});

test('original streams cover the whole capture and point to immutable R2 parts', () => {
  const {recordingParts} = require('../site/app.js');
  const originals = require('../recordings.json');
  assert.throws(() => recordingParts('missing'), /Invalid recording/);
  for (const d of catalog) {
    const source = originals[d.id];
    assert.equal(source.resolution, d.resolution);
    assert.equal(source.sha256, d.original.sha256);
    assert.equal(d.original.codecs.includes('mp4a.40.2'), d.audio !== 'Silent');
    const text = fs.readFileSync('dist/' + d.original.playlist, 'utf8');
    const digest = createHash('sha256').update(text).digest('hex');
    assert.equal(d.original.playlist, 'streams/' + d.id + '.' + digest + '.m3u8');
    const {init, parts, duration} = recordingParts(text);
    assert.ok(Math.abs(duration - d.duration) < 0.15);
    assert.equal(parts[0].start, 0);
    assert.deepEqual([init, ...parts.map(p => p.url)], source.parts.map(([, , hash], i) =>
      'https://assets-demolab.tsilva.eu/site-assets/' + hash + '/hero/' + d.id + '.original.' + i + '.mp4?v=' + hash));
  }
});
