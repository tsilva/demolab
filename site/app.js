'use strict';

const number = n => n.toLocaleString('en-US');
const usd = n => '$' + n.toFixed(n < 0.1 ? 4 : 2);
const clock = n => Math.floor(Math.round(n) / 60) + ':' + String(Math.round(n) % 60).padStart(2, '0');
const compact = n => new Intl.NumberFormat('en-US', {notation: 'compact', maximumFractionDigits: 2}).format(n);
const escapeText = text => String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');
const ytURL = id => /^[A-Za-z0-9_-]{11}$/.test(id) ? 'https://www.youtube-nocookie.com/embed/' + id + '?autoplay=1' : null;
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
    '<path d="M0 190' + commands + 'H1000V190Z" fill="#c7fc5217"/>' +
    '<path d="M0 190' + commands + 'H1000" vector-effect="non-scaling-stroke" fill="none" stroke="#c7fc52" stroke-width="2"/></svg>' +
    '<div class="between small"><span>0:00</span><span>' + (metric === 'cost' ? usd(total) : number(total) + ' tokens') + ' in ' + clock(d.seconds) + '</span></div>';
}

const zip = d => '<a class="button secondary" href="sources/' + d.id + '.zip" download>↓ &nbsp; Source ZIP</a>';
function sourceActions(d) {
  const folder = 'https://github.com/tsilva/demolab/tree/main/demos/' + encodeURIComponent(d.id);
  return '<div class="actions source-actions">' +
    '<a class="button" href="' + folder + '" target="_blank" rel="noopener">Browse on GitHub ↗</a>' +
    zip(d) + '</div>';
}

const comparisons = [
  ['all', 'All runs'],
  ['open', 'Open theme', 'Open theme'],
  ['porto', 'Gunas da Ribeira', 'Porto'],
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

const platformName = d => d.platform === 'Mac' ? 'Apple silicon' : d.platform;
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

function boot(data) {
  const runs = data.map(stats);
  const get = id => runs.find(d => d.id === id);
  const slides = ['syzygy','gunas-astra','syzygy-a1200','singularity-deepseek','tidal'].map(get).filter(Boolean);
  if (!slides.length) slides.push(runs[0]);
  const main = document.querySelector('#main');
  const state = {slide: 0, query: '', key: 'released', ascending: false};
  const link = d => '#run/' + d.id;
  const still = (d, n=0) => 'stills/' + d.id + '-' + n + '.jpg';
  const desc = d => escapeText(d.model) + ' &nbsp; / &nbsp; ' + escapeText(platformName(d));
  const title = d => escapeText(d.title);
  const fact = (k,v) => '<div><dt>' + k + '</dt><dd>' + v + '</dd></div>';
  const costType = d => d.rates ? 'Est. API cost' : 'Recorded cost';
  function feature() {
    const d = slides[state.slide];
    return '<img class="cover" alt="" src="' + still(d) + '"><div class="shade"></div>' +
      '<div class="copy"><div class="eyebrow"><i></i>Featured demo &nbsp; / &nbsp; ' + escapeText(platformName(d)) + '</div>' +
      '<h1' + (d.title.length > 10 ? ' class="long"' : '') + '>' + title(d) + '</h1><p>' + escapeText(d.model) + ' <b>·</b> ' + number(d.bytes) + ' bytes <b>·</b> ' + clock(d.duration) + '</p>' +
      '<div class="actions"><a class="button" href="' + link(d) + '">' + (d.youtubeId ? '▶ &nbsp; Watch demo' : 'Explore run &nbsp; ↗') + '</a>' + zip(d) + '</div></div>' +
      '<div class="arrows"><span>0' + (state.slide+1) + ' / 0' + slides.length + '</span>' +
      '<button data-move="-1" aria-label="Previous featured demo">←</button><button data-move="1" aria-label="Next featured demo">→</button></div>';
  }
  const columns = [['model','Model'],['released','Released'],['title','Demo'],['platform','Target platform'],['bytes','Bytes'],['seconds','Build'],['count','Calls'],['tokens','Tokens'],['cost','Cost · USD']];
  function gallery() {
    const [page,selection,focus] = route();
    const comparison = page === 'compare' && comparisons.find(([id]) => id === selection);
    const legacyAmiga = page === 'compare' && selection === 'amiga';
    state.query = legacyAmiga ? 'Amiga 1200' : comparison?.[3] || '';
    state.slide = Math.max(0, slides.findIndex(d => focus ? d.id === focus : legacyAmiga && d.platform === state.query));
    main.innerHTML = '<section class="feature" aria-label="Featured demos">' + feature() + '</section>' +
      '<section class="archive"><div class="between"><div><h2>Demo archive <sup id="count" aria-live="polite"></sup></h2>' +
      '<p class="limit">One executable per demo, up to 64 KB (65,536 bytes) including embedded assets.</p></div>' +
      '<input type="search" aria-label="Search demos, models, platforms and harnesses" placeholder="Search demo, model or platform…"></div>' +
      '<div id="results"></div><p class="note">Model release dates from <a href="https://models.dev/">Models.dev ↗</a>. Build time includes testing. ' +
      '* Recorded OpenRouter cost. Other costs are API estimates. <a href="catalog.json" download>Download JSON ↓</a></p></section>';
    main.querySelector('input').value = state.query;
    drawTable();
    return comparison;
  }
  function drawTable() {
    const sections = archiveSections(runs, state.query, state.key, state.ascending);
    main.querySelector('#count').textContent = sections.reduce((sum,s) => sum + s.rows.length,0);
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
    const prompts = [...new Set(rows.map(d => '<p><strong>' + escapeText(platformName(d)) +
      (d.brief ? ' · ' + title(d) + ' brief' : ' · Original prompt') + '</strong> ' + escapeText(d.prompt) + '</p>'))];
    const brief = '<details class="prompt"><summary>' + (prompts.length > 1 ? (rows.every(d => d.brief) ? 'View briefs' : 'View prompts and briefs') :
      rows[0].brief ? 'View brief' : 'View prompt') + '</summary>' + prompts.join('') + '</details>';
    return '<section class="challenge" id="' + id + '"><div class="between"><h3>' + label +
      ' <sup>' + rows.length + '</sup></h3>' + brief + '</div>' +
      '<div class="scroll comparison"><table aria-label="' + label + ' comparison"><thead><tr>' + columns.map(([k,name]) => '<th scope="col"' +
        (state.key===k ? ' aria-sort="' + (state.ascending?'ascending':'descending') + '"' : '') + '><button data-key="' + k + '">' +
        name + (state.key===k ? (state.ascending?' ↑':' ↓') : '') + '</button></th>').join('') +
      '</tr></thead><tbody>' + rows.map(d => '<tr' + (d.id===focus?' class="selected"':'') + '><td>' + escapeText(d.model) +
        '<small>' + escapeText(harness(d)) + '</small></td><td>' + d.released + '</td><td><a href="' + link(d) + '"><img src="' + still(d) + '" alt="">' +
        '<span>' + title(d) + '<small>' + (d.portOf ? 'Port · ' : '') + (d.youtubeId ? '▶ ' : '') + clock(d.duration) +
        '</small></span></a></td><td class="target">' + escapeText(platformName(d)) + '</td><td>' + number(d.bytes) +
        '</td><td>' + clock(d.seconds) + '</td><td>' + d.count + '</td><td>' + number(d.tokens) + '</td><td>' +
        usd(d.cost) + (d.rates?'':'*') + '</td></tr>').join('') + '</tbody></table></div></section>';
  }
  function media(d) {
    return '<div class="media"><div class="screen"><img src="' + still(d) + '" alt="' + title(d) + ' still 1">' +
      (d.youtubeId ? '<button class="button" data-play>▶ &nbsp; Play on this page</button>' : '') + '</div>' +
      '<div class="strip">' + [0,1,2].map(n => '<button data-frame="' + n + '" aria-label="View still ' + (n+1) + '"><img src="' + still(d,n) + '" alt=""></button>').join('') +
      '<span>' + (d.youtubeId ? '<a href="https://youtu.be/' + d.youtubeId + '">YouTube ↗</a>' : 'Stills · YouTube pending') + '</span></div></div>';
  }
  function detail(d) {
    const paired = d.portOf ? get(d.portOf) : runs.find(r => r.portOf === d.id);
    const comparison = comparisonFor([d]);
    const models = new Set(comparisonRows(runs,comparison[0]).filter(r => r.prompt === d.prompt).map(r => r.modelId));
    const steps = d.calls.map(([t,f,c,o,r,cost],i) => '<tr><td>' + (i+1) + '</td><td>' + clock(t) + '</td><td>' + number(f) +
      '</td><td>' + number(c) + '</td><td>' + number(o) + '</td><td>' + number(r) + '</td><td>$' + cost.toFixed(6) + '</td></tr>').join('');
    main.innerHTML = '<section class="page"><a class="back" href="#gallery">← Gallery</a><div class="between title"><div><h1>' + title(d) +
      '</h1><p>' + desc(d) + ' &nbsp; / &nbsp; ' + d.date + '</p><p class="harness">Harness · ' + escapeText(harness(d)) + '</p></div>' + sourceActions(d) + '</div><div class="run">' + media(d) +
      '<aside><div class="eyebrow">Build summary</div><dl>' + fact('Executable', number(d.bytes)+' B') + fact('Build time',clock(d.seconds)) +
      fact(costType(d),usd(d.cost)) + fact('Tokens',compact(d.tokens)) + fact('Calls',d.count) + fact('Effort',escapeText(d.effort)) +
      '</dl><p>' + d.resolution + ' · ' + d.fps + ' fps · ' + d.audio + ' · ' + clock(d.duration) + '</p>' +
      (models.size > 1 ? '<a class="more" href="#compare/' + comparison[0] + '/' + d.id +
        '">Compare ' + models.size + ' models · ' + comparison[1] + ' ↗</a>' : '') +
      (d.platform === 'Amiga 1200' ? '<p class="note">Tested in emulation.</p>' : '') +
      (paired ? '<a class="more" href="' + link(paired) + '">See the ' + escapeText(platformName(paired)) + ' version ↗</a>' : '') +
      '</aside></div><section class="block"><div class="eyebrow">' + (d.brief ? 'Build brief · summarized' : 'Original prompt') +
      '</div><blockquote>' + escapeText(d.prompt) + '</blockquote></section>' +
      '<section class="block"><div class="between"><h2>Build trajectory</h2><select aria-label="Chart metric" id="metric"><option value="tokens">Cumulative tokens</option><option value="cost">Cumulative cost</option></select></div>' +
      '<div id="chart">' + chart(d,'tokens') + '</div><dl class="usage">' + fact('Total tokens',number(d.tokens)) + fact('Uncached input',number(d.fresh)) +
      fact('Cached input',number(d.cached)) + fact('Output',number(d.output)) + fact('Of which reasoning',number(d.reasoning)) + '</dl>' +
      (d.sessionExtra ? '<p class="note">Session totals include 473 input and 10 output tokens ($0.0000523) beyond the plotted calls.</p>' : '') +
      '<details><summary>Inspect all ' + d.count + ' model calls</summary><div class="scroll"><table><thead><tr><th>Call</th><th>Elapsed</th><th>Uncached</th><th>Cached</th><th>Output</th><th>Reasoning</th><th>USD</th></tr></thead><tbody>' + steps +
      '</tbody></table></div></details><details><summary>Tool timeline · ' + d.actions.length + ' events</summary><ol>' +
      d.actions.map(([t,k]) => '<li><time>' + clock(t) + '</time> ' + escapeText(k) + '</li>').join('') + '</ol></details>' +
      '<p class="note">' + (d.rates ? 'Estimated from ' + d.priceDate + ' standard rates per million tokens. Uncached $' + d.rates.uncached_input + ', cached $' + d.rates.cached_input + ', output $' + d.rates.output + '. <a href="' + escapeText(d.priceSource) + '">Pricing reference ↗</a>' : 'Recorded by OpenCode via OpenRouter.') +
      '</p></section><section class="block"><div class="between"><h2>Source code</h2>' + sourceActions(d) +
      '</div><p>Extract the ZIP and run this command inside the folder. ' + (d.platform==='Mac'?'Use an Apple silicon Mac with Xcode Command Line Tools and Python 3.11.':'Use Python 3.11 and m68k-elf GNU Binutils. See BUILD.md for details.') +
      '</p><pre>' + escapeText(d.command) + '</pre><p>Output &nbsp; <code>' + escapeText(d.binary) + '</code></p><p class="note">Original SHA-256 &nbsp; <code>' + d.sha256 +
      '</code></p></section></section>';
  }
  const route = () => location.hash.slice(1).split('/');
  function render() {
    const [page,id] = route();
    const d = page === 'run' && get(id);
    const comparison = d ? detail(d) : gallery();
    document.title = (d ? d.title + ' · ' + d.model : comparison?.[1] || '64K experiments') + ' · DemoLab';
    const target = comparison && !comparison[3] && main.querySelector('#' + comparison[0]);
    if (target) target.scrollIntoView();
    else if (page === 'about' || page === 'compare') main.querySelector('.archive').scrollIntoView();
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
    const {move,key,frame} = b.dataset;
    if (move) {
      state.slide=(state.slide + Number(move) + slides.length) % slides.length;
      document.querySelector('.feature').innerHTML=feature();
      document.querySelector('[data-move="' + move + '"]').focus({preventScroll:true});
    }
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
      const img = document.createElement('img');
      img.alt=d.title+' still '+(Number(frame)+1);
      img.src=still(d,frame);
      const screen=main.querySelector('.screen');
      screen.replaceChildren(img);
      if (d.youtubeId) screen.insertAdjacentHTML('beforeend','<button class="button" data-play>▶ &nbsp; Play on this page</button>');
    }
    if ('play' in b.dataset && ytURL(d.youtubeId)) {
      const player=document.createElement('iframe');
      player.title=d.title+' on YouTube';
      player.allow='autoplay; encrypted-media; picture-in-picture; fullscreen';
      player.allowFullscreen=true;
      player.referrerPolicy='strict-origin-when-cross-origin';
      player.src=ytURL(d.youtubeId);
      b.parentElement.replaceChildren(player);
    }
  });
  window.addEventListener('hashchange',render);
  render();
}
if (typeof module!=='undefined') module.exports={stats,chart,ytURL,clock,sourceActions,comparisonRows,comparisonFor,searchRows,archiveSections};
else boot(catalog);
