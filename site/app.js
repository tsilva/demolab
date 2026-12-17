'use strict';

const number = n => n.toLocaleString('en-US');
const usd = n => '$' + n.toFixed(n < 0.1 ? 4 : 2);
const clock = n => Math.floor(Math.round(n) / 60) + ':' + String(Math.round(n) % 60).padStart(2, '0');
const compact = n => new Intl.NumberFormat('en-US', {notation: 'compact', maximumFractionDigits: 2}).format(n);
const escapeText = text => String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');
const ytURL = id => /^[A-Za-z0-9_-]{11}$/.test(id) ? 'https://www.youtube-nocookie.com/embed/' + id + '?autoplay=1&playsinline=1&fs=0' : null;
function stats(d) {
  const sums = d.calls.reduce((a, row) => a.map((n, i) => n + row[i + 1]), d.sessionExtra || [0,0,0,0,0]);
  const [fresh, cached, output, reasoning, cost] = sums;
  return {...d, fresh, cached, output, reasoning, cost, tokens: fresh + cached + output, count: d.calls.length};
}

function chart(d, metric) {
  let total = 0;
  const points = d.calls.map(([t, fresh, cached, output, , cost]) => {
    total += metric === 'cost' ? cost : fresh + cached + output;
    return [t, total];
  });
  const commands = points.map(([t, value]) => 'H' + (t / d.seconds * 1000).toFixed(2) + 'V' + (190 - value / total * 180).toFixed(2)).join('');
  return '<svg class="plot" viewBox="0 0 1000 200" preserveAspectRatio="none" role="img" aria-label="Cumulative ' + metric + ' by elapsed time">' +
    '<defs><linearGradient id="signal"><stop stop-color="#aa89ff"/><stop offset=".48" stop-color="#ff94c7"/>' +
    '<stop offset=".74" stop-color="#ffcb86"/><stop offset="1" stop-color="#c7fc52"/></linearGradient></defs>' +
    '<path d="M0 190' + commands + 'H1000V190Z" fill="url(#signal)" fill-opacity=".12"/>' +
    '<path d="M0 190' + commands + 'H1000" vector-effect="non-scaling-stroke" fill="none" stroke="url(#signal)" stroke-width="2"/></svg>' +
    '<div class="between small"><span>0:00</span><span>' + (metric === 'cost' ? usd(total) : number(total) + ' tokens') + ' in ' + clock(d.seconds) + '</span></div>';
}

const offline = typeof location !== 'undefined' && location.protocol === 'file:';
const root = offline ? '' : '/';
// The release catalog carries the exact URLs for dynamically selected files.
// An offline build has no release index and retains relative paths.
function galleryAsset(path, index = typeof releaseAssets === 'undefined' ? null : releaseAssets) {
  if (offline || index === null) return root + path;
  if (!Object.hasOwn(index, path)) throw new Error('Missing gallery asset: ' + path);
  return index[path];
}
// Only the single-variant VOD playlists written by tools/recordings.py.
function recordingParts(text) {
  const init = text.match(/^#EXT-X-MAP:URI="([^"]+)"$/m)?.[1];
  let duration = 0;
  const parts = Array.from(text.matchAll(/^#EXTINF:([\d.]+),\n([^\n]+)$/gm), ([, seconds, url]) => {
    const start = duration;
    duration += Number(seconds);
    return {start, url};
  });
  if (!init || !parts.length || !(duration > 0) || !text.includes('#EXT-X-ENDLIST')) {
    throw new Error('Invalid recording playlist');
  }
  return {init, parts, duration};
}

// Prefer explicit CORS fetches. Some browsers advertise native HLS support
// but reject playlists whose fragments are hosted on a different origin.
function streamRecording(video, original, fallback) {
  const playlist = '/' + original.playlist;
  const mime = 'video/mp4; codecs="' + original.codecs + '"';
  const controller = new AbortController();
  const {signal} = controller;
  let objectUrl;
  function stop() {
    controller.abort();
    if (objectUrl) URL.revokeObjectURL(objectUrl);
  }
  function failed() {
    if (signal.aborted) return;
    stop();
    fallback();
  }
  video.addEventListener('error', failed, {signal});
  if (window.MediaSource?.isTypeSupported(mime)) {
    const source = new MediaSource();
    async function read(url) {
      const response = await fetch(url, {signal, credentials:'omit'});
      if (!response.ok) throw new Error('Recording unavailable');
      return response;
    }
    async function start() {
      const {init, parts, duration} = recordingParts(await (await read(playlist)).text());
      const buffer = source.addSourceBuffer(mime);
      source.duration = duration;
      let first = 0, next = 0, fetching = false;
      async function append(url) {
        fetching = true;
        const data = await (await read(url)).arrayBuffer();
        fetching = false;
        if (!signal.aborted) buffer.appendBuffer(data);
      }
      async function fill() {
        if (signal.aborted || fetching || buffer.updating || source.readyState === 'closed') return;
        const time = video.currentTime;
        const target = parts.findLastIndex(part => part.start <= time);
        if (target < first || target > next) {
          // A distant seek needs the preceding fragment for audio overlap.
          first = next = Math.max(0, target - 1);
          if (buffer.buffered.length) return buffer.remove(0, duration + 1);
        }
        if (target > first + 2) {
          first = target - 1;
          return buffer.remove(0, parts[first].start - 0.1);
        }
        if (next < parts.length && parts[next].start < time + 10) {
          await append(parts[next++].url);
        } else if (next === parts.length && source.readyState === 'open') {
          source.endOfStream();
        }
      }
      const pump = () => fill().catch(failed);
      buffer.addEventListener('error', failed, {signal});
      buffer.addEventListener('updateend', pump, {signal});
      video.addEventListener('timeupdate', pump, {signal});
      video.addEventListener('seeking', pump, {signal});
      await append(init);
    }
    source.addEventListener('sourceopen', () => start().catch(failed), {once:true, signal});
    video.src = objectUrl = URL.createObjectURL(source);
  } else if (video.canPlayType('application/vnd.apple.mpegurl')) {
    video.crossOrigin = 'anonymous';
    video.src = playlist;
  } else {
    failed();
  }
  return stop;
}

function runLink(d, watch = false) {
  if (offline) return '#run/' + d.id + (watch ? '/watch' : '');
  return d.path + (watch ? '#watch' : '');
}

const downloadIcon = '<svg aria-hidden="true" viewBox="0 0 20 20"><path d="M10 1v12m-5-5 5 5 5-5M2 14v4h16v-4"/></svg>';
function sourceActions(d) {
  const download = d.download;
  const folder = 'https://github.com/tsilva/demolab/tree/main/' + d.sourcePath;
  return '<div class="actions source-actions">' +
    (download ? '<a class="button" href="' + galleryAsset('downloads/' + d.id + '.' + download.extension) + '" download>' + downloadIcon + 'Download ' + escapeText(download.format) + '</a>' : '') +
    '<a class="button' + (download ? ' secondary' : '') + '" href="' + folder + '" target="_blank" rel="noopener">Browse on GitHub<svg aria-hidden="true" viewBox="0 0 20 20"><path d="M4 16 16 4M5 4h11v11"/></svg></a>' +
    '<a class="button secondary" href="' + galleryAsset('sources/' + d.id + '.zip') + '" download>' + downloadIcon + 'Source ZIP</a></div>';
}

const comparisons = [
  ['all', 'All runs'],
  ['open', 'Open theme', 'Open theme'],
  ['porto', 'Gunas', 'Porto'],
  ['lacuna', 'LACUNA', 'Open theme', 'LACUNA'],
  ['singularity', 'SINGULARITY', 'Open theme', 'SINGULARITY']
];

function comparisonFor(runs) {
  if (!runs.length) return comparisons[0];
  const matches = ([, ,group,title]) => runs.every(d => d.group === group && (!title || d.title === title));
  return comparisons.find(c => c[3] && matches(c)) || comparisons.find(matches) || comparisons[0];
}

function comparisonRows(runs, selection, key = 'released', ascending = false) {
  const [, , group, title] = comparisons.find(([id]) => id === selection) || comparisons[0];
  const value = d => key === 'platform' ? platformName(d) : d[key];
  return runs.filter(d => (!group || d.group === group) && (!title || d.title === title))
    .sort((a,b) => {
      const x = value(a), y = value(b);
      return (ascending ? 1 : -1) * (typeof x === 'string' ? x.localeCompare(y) : x - y)
        || a.model.localeCompare(b.model) || a.title.localeCompare(b.title) || Number(!!a.portOf) - Number(!!b.portOf);
    });
}

const platformName = d => d.platform === 'Mac' ? 'Apple Silicon' : d.platform;
const platformLaunch = new Map([
  ['Mac', '2020-11'],
  ['PlayStation', '1994-12'],
  ['Game Boy', '1989-04'],
  ['NES', '1985-10'],
  ['Vectrex', '1982-11'],
  ['IBM PC CGA', '1981-08'],
  ['Atari 2600', '1977-09'],
  ['Amiga 1200', '1992-10'],
  ['ZX Spectrum 48K', '1982-04']
]);
const platformIcons = new Map([
  ['IBM PC CGA', '<path fill="#f3eddf" d="M2 1h20v16H2zM1 18h22v5H1z"/>' +
    '<path fill="#161423" d="M4 3h16v12H4zM14 19h7v2h-7z"/><path fill="#56ffff" d="M6 5h6v2H6zM6 7h3v2H6z"/>' +
    '<path fill="#ff55ff" d="M9 10h8v3H9z"/>'],
  ['Game Boy', '<path fill="#dad5cf" d="M4 1h16v18q0 4-4 4H4z"/><path fill="#454252" d="M6 3h12v9H6z"/>' +
    '<path fill="#bad36e" d="M8 4h8v7H8z"/><path fill="#252436" d="M8 14h2v2h2v2h-2v2H8v-2H6v-2h2z"/>' +
    '<g fill="#a02a60"><circle cx="14.5" cy="17.5" r="1.5"/><circle cx="17.5" cy="15.5" r="1.5"/></g>'],
  ['NES', '<path fill="#dad5cf" d="M0 4h24v16H0z"/><path fill="#302e35" d="M1 6h22v12H1z"/>' +
    '<path fill="#aaa9ae" d="M4 8h2v3h3v2H6v3H4v-3H2v-2h2zM10 13h4v2h-4z"/>' +
    '<g fill="#ff4844"><circle cx="17" cy="14" r="1.8"/><circle cx="21" cy="14" r="1.8"/></g>'],
  ['Vectrex', '<rect x="4" y="1" width="16" height="22" rx="3" fill="#b9b9cf"/>' +
    '<path fill="#101019" d="M6 3h12v15H6zM8 20h8v1H8z"/>' +
    '<path fill="none" stroke="#88ffff" stroke-width="1.4" d="m7 6 5 10 5-10-5 5Z"/>'],
  ['Atari 2600', '<path fill="#ff514c" d="M10.5 2h3v20h-3zM6.5 2h3C9.5 14 8 19 1 22v-4C5.5 15 6.5 11 6.5 2ZM17.5 2h-3C14.5 14 16 19 23 22v-4C18.5 15 17.5 11 17.5 2Z"/>'],
  ['PlayStation', '<path fill="#ffcb32" d="M8 13 1.8 15.3Q-2 17 2 18.4L8 20v-2l-4-1 4-1.6Z"/>' +
    '<path fill="#28c6aa" d="M13 16.6q5-2.2 9-.7 3.8 1.3-.3 3L13 22v-2.2l7-2.5q-1.6-.7-7 1.4Z"/>' +
    '<path fill="#477cff" d="m2 18.4 6-2.2v2.1l-2.8 1Z"/>' +
    '<path fill="#ff394b" d="M8.8 2 15 3.9q4.7 1.4 4.7 6.1 0 5.3-5.3 3.4V7.9q0-1.8-1.1-1.9-.9-.1-.9 1.4V22l-3.6-1.1Z"/>'],

  ['Mac', '<path fill="currentColor" d="M17.3.8c.1 1.4-.5 2.8-1.3 3.8-1 1.1-2.2 1.8-3.6 1.7-.1-1.3.5-2.7 1.4-3.7C14.7 1.6 16 .9 17.3.8ZM20.9 8.3c-3.9 2.3-3.3 7.5.8 9-.6 1.7-1.4 3-2.4 4.3-1.1 1.4-2.1 2-3.8 1.3-2.2-.9-3.5-.9-5.7 0-1.7.7-2.8.1-4-1.4C2.5 17.4.7 11 4.2 7.9c1.6-1.6 3.8-2.1 6-1.3 1.2.4 1.8.9 2.9.4 2.7-1.1 5.7-1.6 7.8 1.3Z"/>'],
  ['ZX Spectrum 48K', '<path fill="#f54242" d="M0 19 8 5h4L4 19Z"/>' +
    '<path fill="#ffda38" d="M4 19 12 5h4L8 19Z"/><path fill="#42df78" d="M8 19 16 5h4l-8 14Z"/>' +
    '<path fill="#42caff" d="M12 19 20 5h4l-8 14Z"/>'],
  // Alternating bands and curved meridians form the Amiga Boing Ball.
  ['Amiga 1200', '<circle cx="12" cy="12" r="11.5" fill="#fff"/>' +
    '<path transform="rotate(22 12 12)" fill="#f32e46" fill-rule="evenodd" d="' +
    'M3.87 3.87A11.5 11.5 0 0 1 20.13 3.87Z M.5 12H23.5A11.5 11.5 0 0 1 20.13 20.13H3.87A11.5 11.5 0 0 1 .5 12Z ' +
    'M12 .5A11.5 11.5 0 0 0 12 23.5A8.13 11.5 0 0 1 12 .5Z M12 .5A8.13 11.5 0 0 1 12 23.5Z"/>']
]);

function platformLabel(d) {
  const icon = platformIcons.get(d.platform);
  const label = escapeText(platformName(d));
  return icon ? '<span><svg aria-hidden="true" viewBox="0 0 24 24">' + icon + '</svg>' + label + '</span>' : label;
}

const harness = d => d.harness + ' ' + d.harnessVersion;
function searchRows(rows, query) {
  const term = query.trim().toLowerCase();
  return rows.filter(d => [d.title,d.model,d.modelId,d.group,d.platform,platformName(d),harness(d)]
    .join(' ').toLowerCase().includes(term));
}

function archiveSections(runs, query, key, ascending) {
  const matches = searchRows(runs, query);
  return comparisons.filter(([, ,group,title]) => group && !title)
    .map(([id,label]) => ({id, label, rows: comparisonRows(matches, id, key, ascending)}))
    .filter(section => section.rows.length);
}

function ports(runs, d) {
  const original = d.portOf || d.id;
  const versions = runs.filter(r => (r.portOf || r.id) === original);
  if (versions.length < 2) return '';
  const launch = r => platformLaunch.get(r.platform) || '';
  versions.sort((a,b) => launch(b).localeCompare(launch(a)) || platformName(a).localeCompare(platformName(b)));
  const items = versions.map(r => {
    const label = platformLabel(r);
    const target = r.id === d.id ? '<strong aria-current="page">' + label + '</strong>'
      : '<a href="' + runLink(r) + '">' + label + '</a>';
    const badge = r.id === original ? '<small>Original</small>' : '';
    const year = launch(r).slice(0,4);
    return '<li>' + target + badge + (year ? '<time>' + year + '</time>' : '') + '</li>';
  });
  return '<nav class="ports" aria-labelledby="ports-title"><h2 class="eyebrow" id="ports-title">Ports</h2>' +
    '<ul>' + items.join('') + '</ul></nav>';
}

function boot(data) {
  document.querySelector('.brand').innerHTML = '<span class="sr-only">DemoLab</span>' + sceneBrand();
  const runs = data.map(stats);
  const get = id => runs.find(d => d.id === id);
  const slides = featuredIds.map(get).filter(d => d?.preview);
  let stopHero;
  const main = document.querySelector('#main');
  const state = {slide: 0, query: '', key: 'released', ascending: false};
  const still = (d, n=0) => galleryAsset('stills/' + d.id + '-' + n + '.jpg');
  const title = d => escapeText(d.title);
  const fact = (k,v) => '<div><dt>' + k + '</dt><dd>' + v + '</dd></div>';
  const costType = d => d.rates ? 'Est. API cost' : 'Recorded cost';
  const columns = [['model','Model'],['released','Released'],['title','Demo'],['platform','Target platform'],['bytes','Bytes'],['seconds','Build'],['tokens','Tokens'],['cost','Cost · USD']];
  function gallery() {
    const [page,selection,focus] = route();
    const comparison = page === 'compare' && comparisons.find(([id]) => id === selection);
    const legacyAmiga = page === 'compare' && selection === 'amiga';
    state.query = legacyAmiga ? 'Amiga 1200' : comparison?.[3] || '';
    state.slide = Math.max(0, slides.findIndex(d => focus ? d.id === focus : legacyAmiga && d.platform === state.query));
    main.innerHTML = '<section class="feature" aria-label="Featured demos" aria-roledescription="carousel"></section>' +
      '<section class="archive wrap" id="archive" tabindex="-1"><div class="between"><div><h2>Demo archive</h2><span id="count" role="status"></span>' +
      '<p class="limit">One executable per demo, up to 64 KB (65,536 bytes) including embedded assets.</p></div>' +
      '<input type="search" aria-label="Search demos, models, platforms and harnesses" placeholder="Search demo, model or platform…"></div>' +
      '<div id="results"></div></section>';
    stopHero = mountHero(main.querySelector('.feature'), slides, state);
    main.querySelector('input').value = state.query;
    drawTable();
    return comparison;
  }
  function drawTable() {
    const sections = archiveSections(runs, state.query, state.key, state.ascending);
    const count = sections.reduce((sum,s) => sum + s.rows.length,0);
    main.querySelector('#count').textContent = count + (count === 1 ? ' demo' : ' demos');
    const results = main.querySelector('#results');
    if (!sections.length) {
      results.innerHTML = '<p class="empty">No matching demos. <button class="more" data-clear>Clear search</button></p>';
      return;
    }
    results.innerHTML =
      '<div class="mobile-sort">Sort by <select id="mobile-sort" aria-label="Comparison column">' +
      columns.map(([k,name]) => '<option value="' + k + '"' + (k === state.key ? ' selected' : '') + '>' + name + '</option>').join('') +
      '</select><button data-key="' + state.key + '">' + (state.ascending?'Ascending ↑':'Descending ↓') + '</button></div>' +
      sections.map(table).join('');
  }
  function table({id,label,rows}) {
    const [, ,focus] = route();
    return '<section class="challenge" id="' + id + '"><h3>' + label + '</h3>' +
      '<div class="scroll comparison"><table aria-label="' + label + ' comparison"><thead><tr>' + columns.map(([k,name]) => '<th scope="col"' +
        (state.key===k ? ' aria-sort="' + (state.ascending?'ascending':'descending') + '"' : '') + '><button data-key="' + k + '">' +
        name + (state.key===k ? (state.ascending?' ↑':' ↓') : '') + '</button></th>').join('') +
      '</tr></thead><tbody>' + rows.map(d => '<tr' + (d.id===focus?' class="selected"':'') + '><td>' + escapeText(d.model) +
        '<small>' + escapeText(harness(d)) + '</small></td><td>' + d.released + '</td><td><a href="' + runLink(d) + '"><img src="' + still(d) + '" alt="">' +
        '<span>' + title(d) + '<small>' + (d.portOf ? 'Port · ' : '') + '▶ ' + clock(d.duration) +
        '</small></span></a></td><td class="target">' + platformLabel(d) + '</td><td>' + number(d.bytes) +
        '</td><td>' + clock(d.seconds) + '</td><td>' + number(d.tokens) + '</td><td>' +
        usd(d.cost) + '</td></tr>').join('') + '</tbody></table></div></section>';
  }
  const playButton = '<button class="button" data-play aria-label="Play">' + playIcon + '</button>';
  function media(d) {
    return '<div class="media" data-platform="' + escapeText(d.platform) + '"><div class="screen"><img src="' + still(d) + '" alt="' + title(d) + ' still 1">' +
      playButton + '</div>' +
      '<div class="strip">' + [0,1,2].map(n => '<button data-frame="' + n + '" aria-pressed="' + (n===0) + '" aria-label="View still ' + (n+1) + '"><img src="' + still(d,n) + '" alt=""></button>').join('') +
      '<span><a href="https://youtu.be/' + d.youtubeId + '">YouTube ↗</a></span></div></div>';
  }
  function selectStill(frame) {
    main.querySelectorAll('[data-frame]').forEach(button => {
      button.setAttribute('aria-pressed',String(button.dataset.frame === frame));
    });
  }
  function youtubePlayer(d) {
    const player=document.createElement('iframe');
    player.title=d.title+' on YouTube';
    player.allow='autoplay; encrypted-media; picture-in-picture';
    player.referrerPolicy='strict-origin-when-cross-origin';
    player.src=ytURL(d.youtubeId);
    return player;
  }
  let stopRecording;
  function playRecording(d) {
    const recording = document.createElement('dialog');
    recording.className = 'recording';
    recording.setAttribute('aria-label', d.title + ' recording');
    recording.innerHTML = '<div class="recording-content"><div class="screen"></div>' +
      '<button class="fullscreen-toggle" type="button"><span class="enter-fullscreen">Fullscreen</span>' +
      '<span class="exit-fullscreen">Exit fullscreen</span></button></div>';
    const content = recording.firstElementChild;
    const button = recording.querySelector('button');
    const screen = recording.querySelector('.screen');
    const video = document.createElement('video');
    video.controls = video.playsInline = video.autoplay = true;
    video.setAttribute('aria-label', d.title + ' · ' + platformName(d));
    video.poster = still(d);
    function playCompact() {
      video.removeAttribute('crossorigin');
      video.addEventListener('error', () => {
        if (video.isConnected) video.replaceWith(youtubePlayer(d));
      }, {once:true});
      video.src = galleryAsset(d.recording);
    }
    screen.append(video);
    if (!offline && (typeof releaseAssets !== 'undefined' || d.original.local)) {
      stopRecording = streamRecording(video, d.original, playCompact);
    } else {
      playCompact();
    }

    button.addEventListener('click', async () => {
      if (document.fullscreenElement === content) {
        await document.exitFullscreen().catch(() => {});
      } else if (recording.matches(':modal')) {
        recording.close();
      } else {
        button.disabled = true;
        try {
          await content.requestFullscreen();
        } catch {
          if (!recording.isConnected) return;
          recording.close();
          recording.showModal();
        } finally {
          button.disabled = false;
          button.focus({preventScroll:true});
        }
      }
    });
    recording.addEventListener('close', () => {
      if (recording.open || !recording.isConnected) return;
      recording.show();
      button.focus({preventScroll:true});
    });
    selectStill(null);
    main.querySelector('.screen').replaceWith(recording);
    recording.show();
  }
  function detail(d) {
    const comparison = comparisonFor([d]);
    const models = new Set(comparisonRows(runs,comparison[0]).filter(r => r.prompt === d.prompt).map(r => r.modelId));
    main.innerHTML = '<section class="page"><div class="backdrop" aria-hidden="true"><img src="' + still(d) + '" alt=""></div>' +
      '<a class="back" href="' + root + '#gallery">' + chevrons + ' Gallery</a>' +
      '<div class="between title"><div class="identity"><h1>' + sceneTitle(d.title) + '</h1>' +
      '<p class="byline"><span>' + escapeText(d.model) + '</span><span>' + escapeText(platformName(d)) +
      '</span><span>' + d.date + '</span></p><p class="harness">' + escapeText(harness(d)) + '</p></div>' +
      sourceActions(d) + '</div><div class="run">' + media(d) +
      '<aside><h2 class="eyebrow">Build summary</h2><dl>' + fact('Executable', number(d.bytes)+' B') + fact('Build time',clock(d.seconds)) +
      fact(costType(d),usd(d.cost)) + fact('Tokens',compact(d.tokens)) + fact('Calls',d.count) + fact('Effort',escapeText(d.effort)) +
      '</dl><p>Capture · ' + d.resolution + ' · ' + d.fps + ' fps · ' + d.audio + ' · ' + clock(d.duration) + '</p>' +
      (models.size > 1 ? '<a class="more" href="' + root + '#compare/' + comparison[0] + '/' + d.id +
        '">Compare ' + models.size + ' models · ' + comparison[1] + ' ↗</a>' : '') +
      (d.id === 'syzygy' && d.download?.extension === 'app.zip' ?
        '<p class="note">Requires Apple Silicon and macOS 13 or later. Unzip the download, open Syzygy.app, and press Escape to exit. ' +
        'macOS may ask you to <a href="https://support.apple.com/en-us/102445#openanyway">approve the first launch</a>.</p>' :
        d.download?.extension === 'z80' ? '<p class="note">Open the Z80 snapshot in a 48K Spectrum emulator. Press Space to exit.' +
        (d.tapeSha256 ? ' You can also load the <a href="' + galleryAsset('downloads/' + d.id + '.tap') + '" download>TAP tape</a> with <code>LOAD ""</code>.' : '') + '</p>' :
        d.platform === 'Atari 2600' ? '<p class="note">Tested in Stella. Open the ROM as an NTSC F4 cartridge.</p>' :
        d.platform === 'PlayStation' && d.download?.extension === 'chd' ?
          '<p class="note">Open the CHD disc image in a PlayStation emulator such as PCSX-ReARMed.' +
          (d.id === 'syzygy-ps1' ? ' For BIN/CUE or PS-X EXE, use the <a href="' + root +
            'downloads/syzygy-ps1.zip" download>compatibility ZIP</a>.' : '') + '</p>' :
        d.platform === 'IBM PC CGA' ? '<p class="note">Tested in DOSBox Pure. Run the COM file in DOS with CGA graphics. Press Escape to exit.</p>' :
        d.platform === 'Game Boy' ? '<p class="note">Open the .gb ROM in Gambatte. Press Start to pause or resume and Select to restart. Contains flashing images.</p>' :
        d.platform === 'NES' ? '<p class="note">Tested in FCEUmm. Open the ROM in an NTSC NES emulator with CNROM support.</p>' :
        d.platform === 'Vectrex' ? '<p class="note">Tested in VecX. Load the cartridge and wait for the startup screen to finish.</p>' :
        d.platform === 'Amiga 1200' && d.download?.extension === 'adf' ?
          '<p class="note">Boot the ADF from DF0: in a PAL Amiga 1200 emulator. The demo starts automatically. Click the left mouse button to exit.</p>' : '') +
      ports(runs, d) +
      '</aside></div><section class="block"><h2 class="eyebrow">' + (d.brief ? 'Build brief · summarized' : 'Original prompt') +
      '</h2><blockquote>' + escapeText(d.prompt) + '</blockquote></section>' +
      '<section class="block"><div class="between"><h2 class="eyebrow">Build trajectory</h2><select aria-label="Chart metric" id="metric"><option value="tokens">Cumulative tokens</option><option value="cost">Cumulative cost</option></select></div>' +
      '<div id="chart">' + chart(d,'tokens') + '</div><dl class="usage">' + fact('Total tokens',number(d.tokens)) + fact('Uncached input',number(d.fresh)) +
      fact('Cached input',number(d.cached)) + fact('Output',number(d.output)) + fact('Of which reasoning',number(d.reasoning)) + '</dl></section></section>';
  }
  const entry = document.body.dataset.run;
  const route = () => entry ? ['run', entry, location.hash.slice(1)] : location.hash.slice(1).split('/');
  function render() {
    const [page,id,action] = route();
    const d = page === 'run' && get(id);
    if (d && !entry && !offline) {
      // Preserve old YouTube links without adding a redirect to browser history.
      location.replace(d.path + location.search + (action === 'watch' ? '#watch' : ''));
      return;
    }
    stopRecording?.();
    stopRecording = null;
    stopHero?.();
    stopHero = null;
    document.body.classList.toggle('showcase', !d);
    const comparison = d ? detail(d) : gallery();
    if (d && action === 'watch') playRecording(d);
    document.title = (d ? d.title + ' · ' + platformName(d) + ' · ' + d.model : comparison?.[1] || '64K experiments') + ' · DemoLab';
    const target = comparison && !comparison[3] && main.querySelector('#' + comparison[0]);
    if (target) target.scrollIntoView();
    else if (page === 'about' || page === 'compare' || page === 'archive') main.querySelector('.archive').scrollIntoView();
    else window.scrollTo(0,0);
  }
  main.addEventListener('input', e => {
    if (e.target.type==='search') {state.query=e.target.value; drawTable();}
  });
  main.addEventListener('change', e => {
    if (e.target.id==='mobile-sort') {state.key=e.target.value;state.ascending=state.key!=='released';drawTable();main.querySelector('#mobile-sort').focus({preventScroll:true});}
    if (e.target.id==='metric') document.querySelector('#chart').innerHTML=chart(get(route()[1]),e.target.value);
  });
  main.addEventListener('click', e => {
    const b = e.target.closest('button');
    if (!b) return;
    const {key,frame} = b.dataset;
    if ('clear' in b.dataset) {
      const input = main.querySelector('input[type=search]');
      state.query = input.value = '';
      drawTable();
      input.focus();
    }
    if (key) {
      const section = b.closest('.challenge');
      state.ascending = key===state.key ? !state.ascending : key!=='released';
      state.key = key;
      drawTable();
      main.querySelector((section ? '#' + section.id + ' thead' : '.mobile-sort') + ' [data-key="' + key + '"]').focus({preventScroll:true});
    }
    const d=get(route()[1]);
    if (frame !== undefined) {
      stopRecording?.();
      stopRecording = null;
      const img = document.createElement('img');
      img.alt=d.title+' still '+(Number(frame)+1);
      img.src=still(d,frame);
      const screen=main.querySelector('.screen');
      selectStill(frame);
      screen.replaceChildren(img);
      screen.closest('.recording')?.replaceWith(screen);
      screen.insertAdjacentHTML('beforeend',playButton);
    }
    if ('play' in b.dataset) playRecording(d);
  });
  window.addEventListener('hashchange',render);
  render();
}
if (typeof module!=='undefined') module.exports={recordingParts,galleryAsset,runLink,ports,stats,chart,ytURL,clock,sourceActions,platformLabel,comparisonRows,comparisonFor,searchRows,archiveSections};
else boot(catalog);
