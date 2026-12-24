'use strict';

const featuredIds = ['syzygy', 'gunas-astra', 'syzygy-a1200', 'singularity-deepseek', 'tidal'];

// Original 100-unit display lettering. Keep the actual title in the heading for
// assistive technology and fall back to text when a new glyph is needed.
const sceneLetters = {
  ' ': '',
  '-': 'M0 39H44V61H0Z',
  4: 'M0 0H27V45H49V0H76V45H86V68H76V100H49V68H0Z',
  6: 'M16 0H81L74 22H30L27 25V38H68L82 52V85L67 100H16L0 84V16ZM27 59V78H55V59Z',
  A: 'M0 100V16L16 0H66L82 16V100H55V69H27V100ZM27 47H55V23H27Z',
  B: 'M0 0H65L80 15V40L70 50L82 61V85L67 100H0ZM27 21V40H54V21ZM27 59V79H55V59Z',
  C: 'M16 0H82L74 24H32L27 29V71L32 76H82L74 100H16L0 84V16Z',
  D: 'M0 0H62L82 20V80L62 100H0ZM28 23V77H49L55 71V29L49 23Z',
  E: 'M0 0H78L70 23H27V39H67V60H27V77H78L70 100H0Z',
  F: 'M0 0H82L74 23H27V41H69L62 63H27V100H0Z',
  G: 'M17 0H83L75 23H31L27 27V73L31 77H56V61H42V41H82V100H17L0 83V17Z',
  I: 'M0 0H28V100H0Z',
  L: 'M0 0H28V76H74L66 100H0Z',
  M: 'M0 100V0H30L49 38L68 0H98V100H72V44L49 84L26 44V100Z',
  N: 'M0 100V0H27L57 53V0H83V100H56L26 48V100Z',
  O: 'M16 0H66L82 16V84L66 100H16L0 84V16ZM27 27V73L31 77H51L55 73V27L51 23H31Z',
  P: 'M0 0H66L82 16V52L66 68H28V100H0ZM28 23V45H55V23Z',
  R: 'M0 0H66L82 16V52L68 66L87 100H56L40 69H27V100H0ZM27 23V46H55V23Z',
  S: 'M16 0H82L74 23H29L26 26V38H66L82 54V84L66 100H0L8 77H53L56 74V62H16L0 46V16Z',
  T: 'M0 0H86L79 25H55V100H27V25H0Z',
  U: 'M0 0H27V73L31 77H51L55 73V0H82V84L66 100H16L0 84Z',
  Y: 'M0 0H28V31L42 45L56 31V0H84V40L56 68V100H28V68L0 40Z',
  Z: 'M0 0H82V21L36 77H82L74 100H0V79L46 23H0Z'
};

const letterWidths = {' ':34, '-':44, 4:86, E:78, G:83, I:28, L:74, M:98, N:83, R:87, T:86, Y:84};

function lettering(text) {
  let x = 0, paths = '';
  for (const letter of text.toUpperCase()) {
    if (sceneLetters[letter] === undefined) return null;
    if (letter !== ' ') paths += '<path transform="translate(' + x + ')" d="' + sceneLetters[letter] + '"/>';
    x += (letterWidths[letter] || 82) + 7;
  }
  return {paths, width:x-7};
}

function sceneBrand() {
  const demo = lettering('Demo'), lab = lettering('Lab');
  return '<svg aria-hidden="true" viewBox="0 0 ' + (demo.width+lab.width+34) + ' 100" fill-rule="evenodd" fill="currentColor">' +
    '<g transform="translate(24) skewX(-13)">' + demo.paths +
    '<g transform="translate(' + (demo.width+9) + ')" fill="var(--green)">' + lab.paths + '</g></g></svg>';
}

function sceneTitle(title) {
  const letters = lettering(title);
  if (!letters) return escapeText(title);
  const {paths,width} = letters;
  return '<span class="sr-only">' + escapeText(title) + '</span>' +
    '<svg class="chrome" aria-hidden="true" width="' + (width+33)/118 + 'em" viewBox="0 -6 ' + (width+33) + ' 118" fill-rule="evenodd">' +
    '<defs><linearGradient id="metal" x2="0" y2="1">' +
    '<stop stop-color="#fff"/><stop offset=".08" stop-color="#c5e1ff"/><stop offset=".31" stop-color="#687cc5"/>' +
    '<stop offset=".49" stop-color="#f6feff"/><stop offset=".505" stop-color="#fff"/>' +
    '<stop offset=".52" stop-color="#190d50"/><stop offset=".62" stop-color="#7739ac"/>' +
    '<stop offset=".81" stop-color="#f58dc3"/><stop offset=".95" stop-color="#ffe4c1"/><stop offset="1" stop-color="#fff"/>' +
    '</linearGradient><g id="letters" transform="translate(28) skewX(-13)">' + paths + '</g></defs>' +
    '<g stroke-linejoin="round"><use href="#letters" y="6" fill="#190c32" stroke="#1b0c39" stroke-width="7"/>' +
    '<use href="#letters" y="4" fill="#49256c" stroke="#a881e1" stroke-width="2"/>' +
    '<use href="#letters" stroke="#160e31" stroke-width="5"/>' +
    '<use href="#letters" fill="url(#metal)" stroke="#fff9ff" stroke-width="1.8"/></g></svg>';
}

// Mirrored transport controls share one silhouette at every size.
const chevrons = '<svg aria-hidden="true" class="chevrons" viewBox="0 0 24 24" fill="currentColor">' +
  '<path d="M1 4h6l6 8-6 8H1l6-8zM11 4h6l6 8-6 8h-6l6-8z"/></svg>';
const playIcon = '<svg aria-hidden="true" class="transport" viewBox="0 0 24 24" fill="currentColor"><path d="M6 3l15 9-15 9z"/></svg>';
const pauseIcon = '<svg aria-hidden="true" class="transport" viewBox="0 0 24 24" fill="currentColor"><path d="M5 4h5v16H5zM14 4h5v16h-5z"/></svg>';

function heroContent(d) {
  return '<h1>' + sceneTitle(d.title) + '</h1>' +
    '<p class="meta"><span>' + escapeText(d.model) + '</span> <b>/</b> <span>' + escapeText(platformName(d)) +
    '</span> <b>/</b> <span>' + number(d.bytes) + ' bytes</span></p>' +
    '<div class="hero-actions">' +
      '<a class="button" href="' + runLink(d, true) + '">' + playIcon + 'Watch demo <span>' + clock(d.duration) + '</span></a>' +
    '<a class="view-run" href="' + runLink(d) + '">Build details ↗</a></div>';
}

function mountHero(root, slides, state) {
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const events = new AbortController();
  const options = {signal: events.signal};
  state.paused ??= motion.matches || !!navigator.connection?.saveData;
  let visible = false, video, progress;
  root.innerHTML = '<div class="shade"></div><div class="copy"></div>' +
    '<div class="hero-bottom"><a class="jump" href="#archive"><span aria-hidden="true"></span>Demo archive</a>' +
    '<div class="reel" role="group" aria-label="Featured demos">' +
    slides.map(d => '<button aria-label="' + escapeText(d.title + ' · ' + platformName(d)) + '">' +
      '<img alt="" src="' + galleryAsset('stills/' + d.id + '-0.jpg') + '"></button>').join('') + '</div>' +
    '<div class="arrows" role="group" aria-label="Slideshow controls">' +
    '<button data-move="-1" aria-label="Previous featured demo">' + chevrons + '</button>' +
    '<button class="toggle"><svg class="progress" aria-hidden="true" viewBox="0 0 44 44">' +
    '<circle cx="22" cy="22" r="21" pathLength="100" fill="none" stroke="currentColor" stroke-width="2" stroke-dasharray="100" stroke-dashoffset="100"/></svg>' +
    '<span aria-hidden="true"></span></button>' +
    '<button data-move="1" aria-label="Next featured demo">' + chevrons + '</button></div></div>';

  const toggle = root.querySelector('.toggle');
  const copy = root.querySelector('.copy');
  const thumbnails = root.querySelectorAll('.reel button');

  function sync() {
    root.classList.toggle('still',state.paused || !visible || document.hidden);
    toggle.setAttribute('aria-label', state.paused ? 'Play slideshow' : 'Pause slideshow');
    toggle.lastElementChild.innerHTML = state.paused ? playIcon : pauseIcon;
    copy.setAttribute('aria-live', state.paused ? 'polite' : 'off');
    if (!visible || document.hidden || state.paused) {
      progress.pause();
      video.pause();
      return;
    }
    progress.play();
    if (!video.hasAttribute('src')) video.src = galleryAsset(slides[state.slide].preview.mp4);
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
    scene.innerHTML = '<img class="wash" alt="" fetchpriority="high" src="' + galleryAsset(d.preview.jpg) + '">' +
      '<video class="cover" muted playsinline preload="none" poster="' + galleryAsset(d.preview.jpg) + '"></video>';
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
    thumbnails.forEach((button,i) => button.setAttribute('aria-pressed',String(i === state.slide)));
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
  thumbnails.forEach((button,i) => {
    button.addEventListener('click',() => show(i));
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

if (typeof module !== 'undefined') module.exports = {featuredIds, lettering};
