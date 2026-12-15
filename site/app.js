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
  ['open', 'Open theme', 'Open theme'],
  ['porto', 'Gunas da Ribeira', 'Porto'],
  ['lacuna', 'LACUNA', 'Open theme', 'LACUNA'],
  ['singularity', 'SINGULARITY', 'Open theme', 'SINGULARITY'],
  ['amiga', 'Amiga', 'Amiga'],
  ['all', 'All runs']
];

function comparisonFor(runs) {
  if (!runs.length) return comparisons[0];
  const matches = ([, ,group,title]) => runs.every(d => d.group === group && (!title || d.title === title));
  return comparisons.find(c => c[3] && matches(c)) || comparisons.find(matches) || comparisons[0];
}

function comparisonRows(runs, selection, key = 'released', ascending = false) {
  const [, , group, title] = comparisons.find(([id]) => id === selection) || comparisons[0];
  return runs.filter(d => (!group || d.group === group) && (!title || d.title === title))
    .sort((a,b) => (ascending ? 1 : -1) * (typeof a[key] === 'string'
      ? a[key].localeCompare(b[key]) : a[key] - b[key]) || a.model.localeCompare(b.model));
}

function boot(data) {
  const runs = data.map(stats);
  const get = id => runs.find(d => d.id === id);
  const featured = ['syzygy','gunas-astra','syzygy-a1200','singularity-deepseek','tidal'].map(get).filter(Boolean);
  if (!featured.length) featured.push(runs[0]);
  const groups = ['All', 'Open theme', 'Porto', 'Amiga'];
  const main = document.querySelector('#main');
  const state = {slide: 0, group: 'All', query: '', sort: 'featured', key: 'released', ascending: false};
  const link = d => '#run/' + d.id;
  const still = (d, n=0) => 'stills/' + d.id + '-' + n + '.jpg';
  const badge = d => d.platform === 'Mac' ? 'Apple silicon' : 'Amiga 1200';
  const desc = d => escapeText(d.model) + ' &nbsp; / &nbsp; ' + badge(d);
  const title = d => escapeText(d.title);
  const fact = (k,v) => '<div><dt>' + k + '</dt><dd>' + v + '</dd></div>';
  const costType = d => d.rates ? 'Est. API cost' : 'Recorded cost';
  const groupButtons = () => '<div class="groups">' + groups.map(g => '<button data-group="' + g + '" aria-pressed="' + (state.group===g) + '">' + g + '</button>').join('') + '</div>';
  const visible = () => runs.filter(d => (state.group === 'All' || d.group === state.group) &&
    [d.model,d.modelId,d.title,d.group,d.platform,badge(d)].join(' ').toLowerCase().includes(state.query.toLowerCase().trim()));
  function feature() {
    const d = featured[state.slide];
    return '<img class="cover" alt="" src="' + still(d) + '"><div class="shade"></div>' +
      '<div class="copy"><div class="eyebrow"><i></i>Featured demo &nbsp; / &nbsp; ' + badge(d) + '</div>' +
      '<h1>' + title(d) + '</h1><p>' + escapeText(d.model) + ' <b>·</b> ' + number(d.bytes) + ' bytes <b>·</b> ' + clock(d.duration) + '</p>' +
      '<div class="actions"><a class="button" href="' + link(d) + '">' + (d.youtubeId ? '▶ &nbsp; Watch demo' : 'Explore run &nbsp; ↗') + '</a>' + zip(d) + '</div></div>' +
      '<div class="arrows"><span>0' + (state.slide+1) + ' / 0' + featured.length + '</span>' +
      '<button data-move="-1" aria-label="Previous featured demo">←</button><button data-move="1" aria-label="Next featured demo">→</button></div>';
  }
  function card(d) {
    return '<a class="card" href="' + link(d) + '"><div class="thumb"><img src="' + still(d) + '" alt="" loading="lazy">' +
      '<span>' + (d.youtubeId ? '▶ ' : '') + clock(d.duration) + '</span></div><div class="between"><h3>' + title(d) +
      '</h3><span class="arrow">↗</span></div><p>' + desc(d) + '</p><div class="details"><span>' + number(d.bytes) +
      ' B</span><span>' + compact(d.tokens) + ' tokens</span><span>' + usd(d.cost) + '</span></div></a>';
  }
  function drawCards() {
    const filtered = visible();
    const priority = ['syzygy','umbra','gunas-astra','singularity-deepseek','syzygy-a1200','deep-signal','tidal'];
    const rank = d => priority.includes(d.id) ? priority.indexOf(d.id) : 99;
    filtered.sort((a,b) => state.sort === 'featured' ? rank(a)-rank(b) : a[state.sort]-b[state.sort]);
    document.querySelector('#compare-link').href = '#compare/' + comparisonFor(filtered)[0];
    document.querySelector('#count').textContent = filtered.length;
    document.querySelector('#cards').innerHTML = filtered.map(card).join('') || '<p>No matching runs. <button data-clear>Clear filters</button></p>';
  }
  function gallery() {
    main.innerHTML = '<section class="feature" aria-label="Featured demos">' + feature() + '</section>' +
      '<section class="archive"><div class="between"><h2>Demo archive <sup id="count"></sup></h2><a class="button secondary" id="compare-link" href="#compare">Compare models ↗</a></div>' +
      '<div class="between tools">' + groupButtons() + '<div class="search"><input type="search" aria-label="Search demos and models" placeholder="Search demo or model…" value="' + escapeText(state.query) + '">' +
      '<select aria-label="Sort demos" id="sort"><option value="featured">Featured</option><option value="cost">Lowest cost</option><option value="tokens">Fewest tokens</option><option value="bytes">Smallest file</option><option value="seconds">Fastest build</option></select></div></div>' +
      '<div id="cards" class="grid"></div></section>';
    document.querySelector('#sort').value = state.sort;
    drawCards();
  }

  const columns = [['model','Model'],['released','Released'],['title','Demo'],['bytes','Bytes'],['seconds','Build'],['count','Calls'],['tokens','Tokens'],['cost','Cost · USD']];
  function compare() {
    const [,selection,focus] = route();
    const [active,label] = comparisons.find(([id]) => id === selection) || comparisons[0];
    const filtered = comparisonRows(runs, active, state.key, state.ascending);
    const shared = filtered.length && filtered.every(d => d.prompt === filtered[0].prompt && !d.brief);
    const summary = shared ? filtered.length + ' models · Same prompt · Apple silicon' :
      active === 'amiga' ? 'Two different briefs · One model · Amiga 1200' : 'All prompts and platforms';
    main.innerHTML = '<section class="page"><div class="eyebrow">Compare models</div>' +
      '<div class="between"><h1>' + label + '</h1><a class="more" href="catalog.json" download>Download JSON ↓</a></div>' +
      '<p>' + summary + '</p><div class="groups tools sets">' +
      comparisons.map(([id,name]) => '<a href="#compare/' + id + '"' + (active===id?' aria-current="page"':'') + '>' +
        name + ' <span>' + comparisonRows(runs,id).length + '</span></a>').join('') + '</div>' +
      (shared ? '<details class="prompt"><summary>View shared prompt</summary><p>' + escapeText(filtered[0].prompt) + '</p></details>' : '') +
      '<div class="mobile-sort">Sort by <select id="mobile-sort" aria-label="Comparison column">' +
      columns.map(([k,name]) => '<option value="' + k + '"' + (k === state.key ? ' selected' : '') + '>' + name + '</option>').join('') +
      '</select><button data-key="' + state.key + '">' + (state.ascending?'Ascending ↑':'Descending ↓') + '</button></div>' +
      '<div class="scroll comparison"><table aria-label="' + label + ' comparison"><thead><tr>' + columns.map(([k,name]) => '<th scope="col"' +
        (state.key===k ? ' aria-sort="' + (state.ascending?'ascending':'descending') + '"' : '') + '><button data-key="' + k + '">' +
        name + (state.key===k ? (state.ascending?' ↑':' ↓') : '') + '</button></th>').join('') +
      '</tr></thead><tbody>' + filtered.map(d => '<tr' + (d.id===focus?' class="selected"':'') + '><td>' + escapeText(d.model) +
        '</td><td>' + d.released + '</td><td><a href="' + link(d) + '"><img src="' + still(d) + '" alt="">' +
        '<span>' + title(d) + (active==='all'?'<small>' + badge(d) + '</small>':'') + '</span></a></td><td>' + number(d.bytes) +
        '</td><td>' + clock(d.seconds) + '</td><td>' + d.count + '</td><td>' + number(d.tokens) + '</td><td>' +
        usd(d.cost) + (d.rates?'':'*') + '</td></tr>').join('') + '</tbody></table></div>' +
      '<p class="note">Model release dates from <a href="https://models.dev/">Models.dev ↗</a>. Build time includes testing. ' +
      (filtered.some(d => !d.rates) ? '* Recorded OpenRouter cost. Other costs are API estimates. ' : 'Costs are API estimates. ') +
      '<a href="#about">Read the method ↗</a></p></section>';
  }
  function media(d) {
    return '<div class="media"><div class="screen"><img src="' + still(d) + '" alt="' + title(d) + ' still 1">' +
      (d.youtubeId ? '<button class="button" data-play>▶ &nbsp; Play on this page</button>' : '') + '</div>' +
      '<div class="strip">' + [0,1,2].map(n => '<button data-frame="' + n + '" aria-label="View still ' + (n+1) + '"><img src="' + still(d,n) + '" alt=""></button>').join('') +
      '<span>' + (d.youtubeId ? '<a href="https://youtu.be/' + d.youtubeId + '">YouTube ↗</a>' : 'Stills · YouTube pending') + '</span></div></div>';
  }
  function detail(d) {
    const paired = d.id==='syzygy' ? get('syzygy-a1200') : d.id==='syzygy-a1200' ? get('syzygy') : null;
    const comparison = comparisonFor([d]);
    const steps = d.calls.map(([t,f,c,o,r,cost],i) => '<tr><td>' + (i+1) + '</td><td>' + clock(t) + '</td><td>' + number(f) +
      '</td><td>' + number(c) + '</td><td>' + number(o) + '</td><td>' + number(r) + '</td><td>$' + cost.toFixed(6) + '</td></tr>').join('');
    main.innerHTML = '<section class="page"><a class="back" href="#gallery">← Gallery</a><div class="between title"><div><h1>' + title(d) +
      '</h1><p>' + desc(d) + ' &nbsp; / &nbsp; ' + d.date + '</p></div>' + sourceActions(d) + '</div><div class="run">' + media(d) +
      '<aside><div class="eyebrow">Build summary</div><dl>' + fact('Executable', number(d.bytes)+' B') + fact('Build time',clock(d.seconds)) +
      fact(costType(d),usd(d.cost)) + fact('Tokens',compact(d.tokens)) + fact('Calls',d.count) + fact('Effort',escapeText(d.effort)) +
      '</dl><p>' + d.resolution + ' · ' + d.fps + ' fps · ' + d.audio + ' · ' + clock(d.duration) + '</p>' +
      (d.platform === 'Mac' ? '<a class="more" href="#compare/' + comparison[0] + '/' + d.id +
        '">Compare ' + comparisonRows(runs,comparison[0]).length + ' models · ' + comparison[1] + ' ↗</a>' : '') +
      (paired ? '<a class="more" href="' + link(paired) + '">See the ' + badge(paired) + ' version ↗</a>' : '') +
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
      ' <a href="#about">Method ↗</a></p></section><section class="block"><div class="between"><h2>Source code</h2>' + sourceActions(d) +
      '</div><p>Extract the ZIP and run this command inside the folder. ' + (d.platform==='Mac'?'Use an Apple silicon Mac with Xcode Command Line Tools and Python 3.11.':'Use Python 3.11 and m68k-elf GNU Binutils. See BUILD.md for details.') +
      '</p><pre>' + escapeText(d.command) + '</pre><p>Output &nbsp; <code>' + escapeText(d.binary) + '</code></p><p class="note">Original SHA-256 &nbsp; <code>' + d.sha256 +
      '</code></p></section></section>';
  }
  function method() {
    main.innerHTML = '<section class="page prose"><div class="eyebrow">Method</div><h1>One file, 64K.</h1>' +
      '<p>Each demo is a program that generates a show when you run it. The limit applies to the executable, including its embedded assets. Recordings, source and development tools are separate.</p>' +
      '<h2>Two Mac challenges</h2><p>The first prompt gave each model creative freedom. The second asked for Gunas da Ribeira do Porto, Portugal. Each entry shows one run, so treat differences as observations, not rankings of model quality.</p>' +
      '<h2>Amiga 1200</h2><p>TIDAL is an original. Syzygy adapts the Mac demo with a flexible size target and access to the original. Both fit in 65,536 bytes. The recordings come from emulation. Physical hardware remains unverified.</p>' +
      '<h2>Where the numbers come from</h2><p>GPT figures cover the creation turn, including coding and testing. DeepSeek figures cover the OpenCode build session. The clocks measure elapsed time. The trajectory plots usage at the end of each model call. Tool labels summarize recorded activity and may group several operations under one label.</p>' +
      '<p>Totals include uncached input, cached input and output. Reasoning tokens count once, inside output. Repeated context can account for millions of cached tokens. DeepSeek uses the recorded session cost. GPT costs use the displayed historical standard API rates, excluding subscriptions and tool charges. The Amiga estimates use the same GPT-6.3 Astra reference rates as the Mac original.</p>' +
      '<h2>Playback and source</h2><p>Where a recording is linked, press play to load YouTube. Expect flashing lights and rapid movement. Each ZIP contains the source and build inputs for one demo. The checksum identifies the original executable. Rebuilding can change Mac UUIDs and signatures.</p><a class="button" href="#compare">Compare runs ↗</a></section>';
  }
  const route = () => location.hash.slice(1).split('/');
  function render() {
    const [page,id] = route();
    state.query = '';
    for (const a of document.querySelectorAll('nav a')) {
      if (a.hash === '#' + (page==='compare' || page==='about' ? page : 'gallery')) a.setAttribute('aria-current','page');
      else a.removeAttribute('aria-current');
    }
    const d = get(id);
    if (page==='compare') compare();
    else if (page==='about') method();
    else if (page==='run' && d) detail(d);
    else gallery();
    document.title = (page==='run' && d ? d.title + ' · ' + d.model : page==='compare' ? 'Compare runs' : page==='about' ? 'Method' : '64K experiments') + ' · DemoLab';
    window.scrollTo(0,0);
  }
  main.addEventListener('input', e => {
    if (e.target.type==='search') {state.query=e.target.value; drawCards();}
  });
  main.addEventListener('change', e => {
    if (e.target.id==='mobile-sort') {state.key=e.target.value;state.ascending=state.key!=='released';compare();}
    if (e.target.id==='sort') {state.sort=e.target.value; drawCards();}
    if (e.target.id==='metric') document.querySelector('#chart').innerHTML=chart(get(route()[1]),e.target.value);
  });
  main.addEventListener('click', e => {
    const b = e.target.closest('button');
    if (!b) return;
    const {move,group,key,frame} = b.dataset;
    if (move) {
      state.slide=(state.slide + Number(move) + featured.length) % featured.length;
      document.querySelector('.feature').innerHTML=feature();
      document.querySelector('[data-move="' + move + '"]').focus({preventScroll:true});
    }
    if (group) {
      state.group=group;
      for (const btn of main.querySelectorAll('[data-group]')) btn.setAttribute('aria-pressed',String(btn.dataset.group===group));
      drawCards();
    }
    if ('clear' in b.dataset) {state.group='All';state.query='';gallery();}
    if (key) {state.ascending=key===state.key ? !state.ascending : key!=='released';state.key=key;compare();}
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
if (typeof module!=='undefined') module.exports={stats,chart,ytURL,clock,sourceActions,comparisonRows,comparisonFor};
else boot(catalog);
