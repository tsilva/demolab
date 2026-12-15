'use strict';

const featuredCopy = {
  'syzygy': 'An eclipse over an endless ocean',
  'gunas-astra': 'A street dance on the Porto waterfront',
  'syzygy-a1200': 'The eclipse returns on the Amiga',
  'singularity-deepseek': 'A rotating world of luminous fractals',
  'tidal': 'A neon skyline above a rolling grid'
};

function heroContent(d) {
  const watch = d.youtubeId ? '/watch' : '';
  return '<div class="eyebrow"><i></i>Featured demo</div>' +
    '<h1' + (d.title.length > 10 ? ' class="long"' : '') + '>' + escapeText(d.title) + '</h1>' +
    '<p class="meta">' + escapeText(d.model) + ' <b>·</b> ' + escapeText(platformName(d)) +
    ' <b>·</b> ' + clock(d.duration) + '</p>' +
    '<p class="caption">' + featuredCopy[d.id] + ', in ' + number(d.bytes) + ' bytes.</p>' +
    '<div class="actions"><a class="button" href="#run/' + d.id + watch + '">' +
    (watch ? '<span aria-hidden="true">▶</span> Watch demo' : 'Explore run ↗') + '</a>' + zip(d) + '</div>';
}

function mountHero(root, slides, state) {
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const events = new AbortController();
  const options = {signal: events.signal};
  state.paused ??= motion.matches || !!navigator.connection?.saveData;
  let visible = false, video, progress;
  root.innerHTML = '<div class="shade"></div><div class="copy"></div>' +
    '<div class="hero-bottom"><a class="jump" href="#archive"><svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true">' +
    '<path d="M4 7l6 6 6-6" fill="none" stroke="currentColor" stroke-width="1.6"/></svg>' +
    '<span>Scroll to </span>demo archive</a>' +
    '<div class="arrows" role="group" aria-label="Slideshow controls">' +
    '<button data-move="-1" aria-label="Previous featured demo">←</button><span class="counter"></span>' +
    '<button data-move="1" aria-label="Next featured demo">→</button>' +
    '<button class="toggle"><svg aria-hidden="true" viewBox="0 0 44 44">' +
    '<circle cx="22" cy="22" r="21" pathLength="100" fill="none" stroke="currentColor" stroke-width="2" stroke-dasharray="100" stroke-dashoffset="100"/></svg>' +
    '<span aria-hidden="true"></span></button></div></div>';

  const toggle = root.querySelector('.toggle');
  const copy = root.querySelector('.copy');
  const counter = root.querySelector('.counter');
  const twoDigits = n => String(n).padStart(2,'0');

  function sync() {
    toggle.setAttribute('aria-label', state.paused ? 'Play slideshow' : 'Pause slideshow');
    toggle.lastElementChild.textContent = state.paused ? '▶' : '❚❚';
    copy.setAttribute('aria-live', state.paused ? 'polite' : 'off');
    if (!visible || document.hidden || state.paused) {
      progress.pause();
      video.pause();
      return;
    }
    progress.play();
    if (!video.hasAttribute('src')) video.src = slides[state.slide].preview.mp4;
    if (!video.ended) {
      const current = video;
      current.play().catch(error => {
        if (current !== video || error.name === 'AbortError') return;
        // A browser may require a gesture. Leave the poster and a working play button.
        if (error.name === 'NotAllowedError') {
          state.paused = true;
          sync();
        }
      });
    }
  }

  function show(index) {
    state.slide = (index + slides.length) % slides.length;
    const d = slides[state.slide];
    const previous = root.querySelector('.scene');
    video?.pause();
    progress?.cancel();
    const scene = document.createElement('div');
    scene.className = 'scene';
    scene.dataset.demo = d.id;
    scene.setAttribute('aria-hidden','true');
    scene.innerHTML = '<img class="wash" alt="" fetchpriority="high" src="' + d.preview.jpg + '">' +
      '<video class="cover" muted playsinline preload="none" poster="' + d.preview.jpg + '"></video>';
    video = scene.querySelector('video');
    video.muted = true;
    root.prepend(scene);
    if (previous) {
      if (motion.matches) previous.remove();
      else {
        const fade = previous.animate([{opacity:1},{opacity:0}],{duration:480,fill:'forwards'});
        fade.onfinish = () => previous.remove();
      }
    }
    copy.innerHTML = heroContent(d);
    counter.textContent = twoDigits(state.slide+1) + ' / ' + twoDigits(slides.length);
    progress = toggle.querySelector('circle').animate(
      [{strokeDashoffset:100},{strokeDashoffset:0}],{duration:7000,fill:'both'});
    progress.onfinish = () => show(state.slide+1);
    sync();
  }

  function pause() {
    state.paused = true;
    sync();
  }
  show(state.slide);
  const observer = new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    sync();
  });
  observer.observe(root);
  document.addEventListener('visibilitychange',sync,options);
  motion.addEventListener('change',pause,options);
  copy.addEventListener('focusin',event => {
    if (event.target.matches(':focus-visible')) pause();
  });
  root.querySelectorAll('[data-move]').forEach(button => {
    button.addEventListener('click',() => show(state.slide + Number(button.dataset.move)));
  });
  toggle.addEventListener('click',() => {
    state.paused = !state.paused;
    sync();
  });
  root.querySelector('.jump').addEventListener('click',event => {
    event.preventDefault();
    const archive = document.querySelector('#archive');
    archive.focus({preventScroll:true});
    archive.scrollIntoView({behavior:motion.matches ? 'instant' : 'smooth'});
  });
  return () => {
    events.abort();
    observer.disconnect();
    progress.onfinish = null;
    progress.cancel();
    video.pause();
  };
}

if (typeof module !== 'undefined') module.exports = {featuredCopy};
