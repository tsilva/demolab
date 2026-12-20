import {build} from 'esbuild';
import {fileURLToPath} from 'node:url';

export async function monitoring(dsn, release) {
  if (!/^https:\/\/[a-f0-9]{32}@o[0-9]+\.ingest\.de\.sentry\.io\/[0-9]+$/.test(dsn)
      || !/^[a-f0-9]{40}$/.test(release)) {
    throw new Error('Invalid public monitoring configuration');
  }
  const result = await build({
    stdin: {
      resolveDir: fileURLToPath(new URL('.', import.meta.url)),
      contents: `
        import {init} from '@sentry/browser';
        if (location.origin === 'https://demolab.tsilva.eu' &&
            !navigator.globalPrivacyControl && navigator.doNotTrack !== '1') {
          init({
            dsn: ${JSON.stringify(dsn)}, release: ${JSON.stringify(release)},
            environment: 'production', sendDefaultPii: false,
            dataCollection: {
              userInfo: false, cookies: false, httpHeaders: false,
              httpBodies: [], urlQueryParams: false
            },
            beforeBreadcrumb: () => null,
            beforeSend(event) {
              delete event.user;
              delete event.request;
              return event;
            }
          });
        }`
    },
    format: 'iife', platform: 'browser', bundle: true, minify: true,
    write: false, define: {__SENTRY_DEBUG__: 'false', __SENTRY_TRACING__: 'false'}
  });
  return result.outputFiles[0].text;
}

// Public browser Config, visible in the site's browser SDK. No upload token.
const browserDsn = 'https://d672e666a03e5ce62146d65f09147f70@o4511061698478080.ingest.de.sentry.io/4512634685096016';

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  process.stdout.write(await monitoring(browserDsn, process.env.GITHUB_SHA));
}
