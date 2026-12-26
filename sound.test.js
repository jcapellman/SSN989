import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createSoundSystem } from './sound.js';

function fakeAudioContext() {
  const calls = { oscillators: 0, sources: 0, masterLevels: [] };
  const param = (onSet = () => {}) => ({
    value: 0,
    setValueAtTime(value) { this.value = value; onSet(value); },
    setTargetAtTime(value) { this.value = value; onSet(value); },
    exponentialRampToValueAtTime(value) { this.value = value; }
  });
  const context = {
    currentTime: 1,
    sampleRate: 8000,
    state: 'suspended',
    destination: {},
    resume() { this.state = 'running'; return Promise.resolve(); },
    createGain() {
      return { gain: param(value => calls.masterLevels.push(value)), connect() {} };
    },
    createOscillator() {
      calls.oscillators++;
      return { frequency: param(), connect() {}, start() {}, stop() {}, type: 'sine' };
    },
    createBuffer(_channels, length) {
      return { getChannelData: () => new Float32Array(length) };
    },
    createBufferSource() {
      calls.sources++;
      return { connect() {}, start() {}, stop() {}, loop: false, buffer: null };
    },
    createBiquadFilter() {
      return { frequency: param(), connect() {}, type: 'lowpass' };
    }
  };
  return { context, calls };
}

test('procedural soundtrack starts on demand and combat cues respect mute', async () => {
  const { context, calls } = fakeAudioContext();
  const sound = createSoundSystem(() => context);

  await sound.start();
  assert.equal(context.state, 'running');
  assert.equal(calls.oscillators, 4);
  assert.equal(calls.sources, 1);

  sound.shot();
  sound.explosion();
  sound.damage();
  sound.ping();
  sound.unlock();
  assert.ok(calls.oscillators > 4);
  assert.ok(calls.sources > 1);

  const played = calls.oscillators;
  assert.equal(sound.toggle(), false);
  sound.explosion();
  assert.equal(calls.oscillators, played);
  assert.equal(calls.masterLevels.at(-1), 0);
  assert.equal(sound.toggle(), true);

  sound.setPaused(true);
  assert.equal(sound.enabled, true);
  sound.setVolume(0.3);
  assert.equal(calls.masterLevels.at(-1), 0.3);
  sound.setVolume(4);
  assert.equal(calls.masterLevels.at(-1), 1);
  sound.toggle();
  sound.setVolume(0.5);
  assert.equal(calls.masterLevels.at(-1), 0);
});

test('audio gracefully disables when Web Audio is unavailable', async () => {
  const sound = createSoundSystem(() => null);
  await sound.start();
  sound.shot();
  sound.explosion();
  assert.equal(sound.toggle(), false);
});
