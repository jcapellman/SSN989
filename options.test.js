import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createOptions, loadOptions } from './options.js';

test('options restore and constrain saved preferences', () => {
  const store = { getItem: () => JSON.stringify({ volume: 130, visuals: 'reduced', haptics: false }) };
  assert.deepEqual(loadOptions(store), { volume: 100, visuals: 'reduced', haptics: false });
});

test('unavailable or invalid storage falls back to safe defaults', () => {
  assert.deepEqual(loadOptions({ getItem: () => '{' }), { volume: 70, visuals: 'full', haptics: true });
  assert.deepEqual(loadOptions({ getItem: () => { throw new Error('unavailable'); } }), { volume: 70, visuals: 'full', haptics: true });
});

test('settings controls adjust volume and visual intensity immediately', () => {
  const controls = Object.fromEntries(['volume', 'visual-effects', 'haptics', 'fullscreen'].map(id => [id, {
    value: '', checked: false, listeners: {},
    addEventListener(event, callback) { this.listeners[event] = callback; },
    setAttribute() {}
  }]));
  const doc = { querySelector: selector => controls[selector.slice(1)], addEventListener() {} };
  const volumes = [];
  const options = createOptions({ setVolume: value => volumes.push(value) }, doc);
  assert.equal(volumes.at(-1), 0.7);
  controls.volume.value = '25';
  controls.volume.listeners.input();
  assert.equal(volumes.at(-1), 0.25);
  controls['visual-effects'].value = 'reduced';
  controls['visual-effects'].listeners.change();
  assert.equal(options.reducedEffects, true);
});
