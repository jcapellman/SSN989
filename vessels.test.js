import test from 'node:test';
import assert from 'node:assert/strict';
import { CAMPAIGNS } from './core.js';
import { createVesselRenderer, hasVesselArtwork } from './vessels.js';

function drawingContext() {
  const calls = [];
  const context = new Proxy({
    createLinearGradient() {
      return { addColorStop() {} };
    }
  }, {
    get(target, property) {
      return property in target ? target[property] : (...args) => calls.push([property, ...args]);
    }
  });
  return { context, calls };
}

test('every campaign vessel has drawable artwork', () => {
  const names = new Set(CAMPAIGNS.flatMap(campaign => campaign.fleet.flatMap(stage =>
    [stage.player.name, stage.enemy.name, stage.boss?.name].filter(Boolean)
  )));
  const renderer = createVesselRenderer(() => ({ getContext: () => drawingContext().context }));
  const { context } = drawingContext();
  for (const name of names) {
    assert.ok(hasVesselArtwork(name), `Missing artwork for ${name}`);
    assert.doesNotThrow(() => renderer.draw(context, 0, 0, 100, 30, name, true));
    assert.doesNotThrow(() => renderer.draw(context, 0, 0, 100, 30, name, false));
  }
  assert.equal(hasVesselArtwork('UNKNOWN CLASS'), false);
  assert.throws(() => renderer.draw(context, 0, 0, 100, 30, 'UNKNOWN CLASS', true), /Missing vessel artwork/);
});

test('vessel sprites are cached per class and side and enemies face the opposite direction', () => {
  const canvases = [];
  const renderer = createVesselRenderer(() => {
    const canvas = { getContext: () => drawingContext().context };
    canvases.push(canvas);
    return canvas;
  });
  const { context, calls } = drawingContext();
  renderer.draw(context, 20, 30, 100, 30, 'SARGO CLASS', true);
  renderer.draw(context, 50, 30, 100, 30, 'SARGO CLASS', true);
  renderer.draw(context, 20, 30, 100, 30, 'SARGO CLASS', false);
  renderer.draw(context, 20, 30, 100, 30, 'TYPE VIIB', false);

  assert.equal(canvases.length, 3);
  const images = calls.filter(call => call[0] === 'drawImage');
  assert.equal(images[0][1], images[1][1]);
  assert.notEqual(images[0][1], images[2][1]);
  assert.deepEqual(calls.filter(call => call[0] === 'scale'), [['scale', -1, 1], ['scale', -1, 1]]);
  assert.deepEqual(calls.filter(call => call[0] === 'translate'), [['translate', 120, 0], ['translate', 120, 0]]);
  assert.equal(calls.filter(call => call[0] === 'save').length, 4);
  assert.equal(calls.filter(call => call[0] === 'restore').length, 4);
});
