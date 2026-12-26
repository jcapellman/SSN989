import { test } from 'node:test';
import assert from 'node:assert/strict';
import { clamp, eraForKills, overlaps } from './core.js';

test('fleet progression unlocks at the specified sink counts', () => {
  assert.equal(eraForKills(0).name, 'GATO CLASS');
  assert.equal(eraForKills(4).name, 'GATO CLASS');
  assert.equal(eraForKills(5).name, 'SKIPJACK CLASS');
  assert.equal(eraForKills(11).name, 'SKIPJACK CLASS');
  assert.equal(eraForKills(12).name, 'SEAWOLF CLASS');
  assert.equal(eraForKills(100).name, 'SEAWOLF CLASS');
});

test('collision requires overlapping bounds', () => {
  const sub = { x: 10, y: 10, w: 20, h: 10 };
  assert.equal(overlaps(sub, { x: 29, y: 19, w: 5, h: 5 }), true);
  assert.equal(overlaps(sub, { x: 30, y: 10, w: 5, h: 5 }), false);
  assert.equal(overlaps(sub, { x: 10, y: 20, w: 5, h: 5 }), false);
});

test('movement remains within the patrol area', () => {
  assert.equal(clamp(-1, 0, 10), 0);
  assert.equal(clamp(5, 0, 10), 5);
  assert.equal(clamp(11, 0, 10), 10);
});
