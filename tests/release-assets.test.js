const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

function gallery(protocol, releaseAssets) {
  const context = {location:{protocol}, module:{}, releaseAssets};
  vm.runInNewContext(fs.readFileSync('site/app.js','utf8'), context);
  return context.module.exports;
}

test('the release catalog selects immutable files and fails closed on omissions', () => {
  const path = 'stills/example-0.jpg';
  const address = version => 'https://cdn.example/site-assets/' + version + '/' + path + '?v=' + version;
  const first = gallery('https:', {[path]:address('a'.repeat(64))});
  const second = gallery('https:', {[path]:address('b'.repeat(64))});
  assert.equal(first.galleryAsset(path), address('a'.repeat(64)));
  assert.equal(second.galleryAsset(path), address('b'.repeat(64)));
  assert.throws(()=>first.galleryAsset('stills/missing.jpg'), /Missing gallery asset/);
  assert.throws(()=>first.galleryAsset('constructor'), /Missing gallery asset/);
  assert.equal(gallery('file:', {}).galleryAsset(path), path);
  assert.equal(gallery('https:').galleryAsset(path), '/' + path);
});

test('both packaged downloads and source archives use the matching release', () => {
  const urls = {'downloads/example.bin':'https://cdn.example/downloads/example.bin?v=1',
    'sources/example.zip':'https://cdn.example/sources/example.zip?v=2'};
  const {sourceActions} = gallery('https:', urls);
  const links = sourceActions({id:'example', sourcePath:'demos/example',
    download:{extension:'bin',format:'Binary'}});
  for (const url of Object.values(urls)) assert.ok(links.includes('href="'+url+'" download'));
});

test('Play uses the direct original on the live site and the portable recording offline', () => {
  const run = {original:{path:'hero/demo.recordings-2026-12-17.mp4'}, recording:'hero/demo.full.mp4'};
  const url = 'https://cdn.example/original.mp4';
  const index = {[run.original.path]:url};
  assert.equal(gallery('https:', index).recordingURL(run), url);
  assert.throws(() => gallery('https:', {}).recordingURL(run), /Missing gallery asset/);
  assert.equal(gallery('file:', index).recordingURL(run), run.recording);
  assert.equal(gallery('http:').recordingURL(run), '/' + run.recording);
  run.original.local = true;
  assert.equal(gallery('http:').recordingURL(run), '/' + run.original.path);
});

test('Play requests playback immediately and leaves a blocked direct link playable', async () => {
  const run = {original:{path:'hero/demo.mp4'}};
  const url = 'https://cdn.example/demo.mp4';
  const {startRecording} = gallery('https:', {[run.original.path]:url});
  const calls = [];
  const video = {play() {
    calls.push(this.src);
    return Promise.reject(new DOMException('Gesture required', 'NotAllowedError'));
  }};
  const started = startRecording(video, run);
  assert.deepEqual(calls, [url]);
  await started;
  assert.equal(video.src, url);
});
