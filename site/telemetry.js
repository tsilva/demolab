'use strict';

(() => {
  const origin = 'https://demolab.tsilva.eu';
  if (location.origin !== origin || navigator.globalPrivacyControl || navigator.doNotTrack === '1') return;

  // Public Config for the gallery's web stream. Only report canonical catalog paths.
  const measurementId = 'G-S7B4ZFGMGC';
  const preference = 'demolab.analytics.v1';
  const disabled = 'ga-disable-' + measurementId;
  const control = document.querySelector('#analytics');
  const canonical = document.querySelector('link[rel="canonical"]')?.href;
  if (!control || !canonical?.startsWith(origin + '/')) return;

  let allowed = false;
  let loaded = false;
  try { allowed = localStorage.getItem(preference) === 'granted'; } catch { /* Per-page consent. */ }

  function update() {
    window[disabled] = !allowed;
    control.hidden = false;
    control.setAttribute('aria-pressed', String(allowed));
    control.textContent = allowed ? 'Turn off Google Analytics' : 'Allow Google Analytics';
    if (loaded) {
      window.gtag('consent', 'update', {analytics_storage: allowed ? 'granted' : 'denied'});
      return;
    }
    if (!allowed) return;

    loaded = true;
    window.dataLayer ??= [];
    window.gtag ??= function () { window.dataLayer.push(arguments); };
    const page = {page_location: canonical, page_referrer: '', page_title: document.title};
    window.gtag('consent', 'default', {
      analytics_storage: 'granted', ad_storage: 'denied',
      ad_user_data: 'denied', ad_personalization: 'denied'
    });
    window.gtag('js', new Date());
    // Each gallery URL is a full document. Let the tag send its one initial view.
    window.gtag('config', measurementId, {
      ...page, send_page_view: true, allow_google_signals: false,
      allow_ad_personalization_signals: false
    });
    const script = document.createElement('script');
    script.async = true;
    script.referrerPolicy = 'no-referrer';
    script.src = 'https://www.googletagmanager.com/gtag/js?id=' + measurementId;
    document.head.append(script);
  }

  control.addEventListener('click', () => {
    allowed = !allowed;
    try {
      if (allowed) localStorage.setItem(preference, 'granted');
      else localStorage.removeItem(preference);
    } catch { /* This setting still works when storage is disabled. */ }
    update();
  });
  update();
})();
