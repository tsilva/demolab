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

test('prefer MediaSource for cross-origin parts even when native HLS is advertised', () => {
  class Source extends EventTarget {
    static isTypeSupported(mime) { return mime.includes('avc1.640033'); }
  }
  const context = {module:{}, window:{MediaSource:Source}, MediaSource:Source, AbortController,
    URL:{createObjectURL:() => 'blob:recording', revokeObjectURL:() => {}}};
  vm.runInNewContext(fs.readFileSync('site/app.js','utf8'), context);
  const original = {playlist:'streams/run.m3u8', codecs:'avc1.640033,mp4a.40.2'};
  const video = Object.assign(new EventTarget(), {canPlayType:() => 'maybe'});
  const stop = context.streamRecording(video, original, assert.fail);
  assert.equal(video.src, 'blob:recording');
  stop();
  context.window.MediaSource = undefined;
  const stopNative = context.streamRecording(video, original, assert.fail);
  assert.equal(video.src, '/streams/run.m3u8');
  assert.equal(video.crossOrigin, 'anonymous');
  stopNative();
});
