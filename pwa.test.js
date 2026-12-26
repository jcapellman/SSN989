import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';

const manifest = JSON.parse(readFileSync(new URL('./manifest.webmanifest', import.meta.url)));

test('Android app manifest declares standalone display and install icons', () => {
  assert.equal(manifest.display, 'standalone');
  assert.equal(manifest.start_url, './');
  assert.ok(manifest.icons.some(icon => icon.sizes === '192x192' && icon.type === 'image/png'));
  assert.ok(manifest.icons.some(icon => icon.sizes === '512x512' && icon.type === 'image/png'));
  assert.ok(manifest.icons.some(icon => icon.purpose === 'maskable'));
  for (const icon of manifest.icons) {
    assert.ok(existsSync(new URL(icon.src, import.meta.url)), `${icon.src} should exist`);
  }
});

test('service worker precaches the game shell for offline launch', () => {
  const serviceWorker = readFileSync(new URL('./sw.js', import.meta.url), 'utf8');
  const appShell = serviceWorker.match(/const APP_SHELL = \[([\s\S]*?)\];/)?.[1];
  assert.ok(appShell, 'service worker should declare its app shell');
  const assets = [...appShell.matchAll(/'([^']+)'/g)].map(([, path]) => path);
  assert.ok(assets.includes('./index.html'));
  assert.ok(assets.includes('./sound.js'));
  assert.ok(assets.includes('./progress.js'));
  assert.ok(assets.includes('./options.js'));
  assert.ok(assets.includes('./vessels.js'));
  assert.ok(assets.includes('./scenery.js'));
  for (const asset of assets) {
    assert.ok(existsSync(new URL(asset, import.meta.url)), `${asset} should exist`);
  }
});

test('PNG install icons have the dimensions declared in the manifest', () => {
  for (const { src, sizes, type } of manifest.icons.filter(icon => icon.type === 'image/png')) {
    const image = readFileSync(new URL(src, import.meta.url));
    assert.equal(image.subarray(1, 4).toString(), 'PNG');
    const expectedSize = Number(sizes.split('x')[0]);
    assert.equal(image.readUInt32BE(16), expectedSize);
    assert.equal(image.readUInt32BE(20), expectedSize);
  }
});
