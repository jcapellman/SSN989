import test from 'node:test';
import assert from 'node:assert/strict';
import { createSceneryRenderer } from './scenery.js';
import { MISSION_IDS } from './core.js';

function context(calls = []) {
  return new Proxy({
    createLinearGradient: () => ({ addColorStop() {} })
  }, {
    get(target, key) {
      return key in target ? target[key] : (...args) => calls.push([key, ...args]);
    }
  });
}

test('mission scenery is cached, scrolls in seamless layers, and replaces the cache for a new mission', () => {
  const canvases = [];
  const renderer = createSceneryRenderer(() => {
    const canvas = { getContext: () => context() };
    canvases.push(canvas);
    return canvas;
  });
  const calls = [];
  const target = context(calls);
  renderer.draw(target, 'escort', 10);
  assert.equal(canvases.length, 3);
  const images = calls.filter(call => call[0] === 'drawImage');
  assert.equal(images.length, 6);
  for (let i = 0; i < 6; i += 2) {
    assert.equal(images[i][1], images[i + 1][1]);
    assert.equal(images[i + 1][2] - images[i][2], 1280);
  }
  assert.notEqual(images[0][2], images[2][2]);
  renderer.draw(target, 'escort', 11);
  assert.equal(canvases.length, 3);
  for (const mission of MISSION_IDS.slice(1)) {
    assert.doesNotThrow(() => renderer.draw(target, mission, 1, true));
  }
  assert.equal(canvases.length, 12);
  calls.length = 0;
  renderer.draw(target, 'volcanic', 1, false);
  const fullBubbles = calls.filter(call => call[0] === 'arc').length;
  calls.length = 0;
  renderer.draw(target, 'volcanic', 1, true);
  assert.ok(calls.filter(call => call[0] === 'arc').length < fullBubbles);
  assert.equal(canvases.length, 12);
  assert.throws(() => renderer.draw(target, 'unknown', 0), /Missing scenery/);
});
