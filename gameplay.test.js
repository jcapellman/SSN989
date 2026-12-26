import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { ERAS, clamp, eraForKills, overlaps, CAMPAIGNS, MISSION_IDS, MEDALS, serviceRank, campaignUnlocked, missionUnlocked } from './core.js';
import { loadProgress, saveProgress } from './progress.js';

const source = readFileSync(new URL('./game.js', import.meta.url), 'utf8')
  .replace(/^import .* from .*;\s*$/gm, '')
  + '\nglobalThis.gameTest = { update, get game() { return game; }, get state() { return state; } };';

class Element {
  constructor() {
    this.listeners = {};
    this.style = {};
    this.dataset = {};
    this.value = '';
    this.children = [];
  }
  addEventListener(type, callback) { (this.listeners[type] ||= []).push(callback); }
  dispatch(type, event = {}) {
    const data = { target: this, currentTarget: this, preventDefault() {}, pointerId: 1, ...event };
    if (type === 'click') {
      this.owner?.owner?.listeners.click?.forEach(callback => callback(data));
      this.owner?.listeners.click?.forEach(callback => callback(data));
    }
    this.listeners[type]?.forEach(callback => callback(data));
  }
  replaceChildren(...children) { this.children = children; }
  setPointerCapture(id) { this.captured = id; }
  setAttribute() {}
  closest(selector) { return selector === 'button' ? (this.isButton ? this : null) : this; }
  focus() { if (this.owner) this.owner.activeElement = this; }
  blur() { if (this.owner?.activeElement === this) this.owner.activeElement = null; }
}

function storage() {
  const values = new Map();
  return {
    getItem: key => values.get(key) ?? null,
    setItem: (key, value) => values.set(key, value)
  };
}

function setup(store = storage()) {
  saveProgress({ service: { missions: ['ww2/escort', 'ww2/minefield', 'ww2/deep'] } }, store);
  const ids = ['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay',
    'overlay-title', 'overlay-copy', 'start', 'game-status', 'era-status', 'notice',
    'mission-select', 'boat-select', 'torpedo-select', 'objective', 'tools-status',
    'campaign-select', 'sonar', 'decoy', 'ability', 'best-score', 'pause', 'sound-toggle', 'fullscreen', 'install', 'game'];
  const elements = Object.fromEntries(ids.map(id => [id, new Element()]));
  elements.game.width = 960;
  elements.game.height = 540;
  elements.game.getContext = () => ({});
  elements['campaign-select'].value = 'ww2';
  elements['mission-select'].value = 'escort';
  elements['torpedo-select'].value = 'standard';
  const touch = Object.fromEntries(['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].map(key => {
    const button = new Element();
    button.dataset.key = key;
    return [key, button];
  }));
  const window = new Element();
  const document = new Element();
  document.owner = window;
  document.getElementById = id => elements[id];
  document.querySelector = selector => elements[selector.slice(1)];
  document.querySelectorAll = selector => selector === '[data-key]' ? Object.values(touch) : [];
  document.createElement = () => new Element();
  for (const [id, element] of Object.entries(elements)) {
    element.owner = document;
    element.isButton = ['start', 'sonar', 'decoy', 'ability', 'pause', 'sound-toggle', 'fullscreen', 'install'].includes(id);
  }
  for (const button of Object.values(touch)) { button.owner = document; button.isButton = true; }
  const audio = { start: async () => {}, setPaused() {}, shot() {}, ping() {}, damage() {}, explosion() {}, unlock() {}, toggle: () => false };
  const context = {
    ERAS, clamp, eraForKills, overlaps, CAMPAIGNS, MISSION_IDS, MEDALS, serviceRank, campaignUnlocked, missionUnlocked, Element, window, document, navigator: {},
    requestAnimationFrame() {},
    createSoundSystem: () => audio,
    createVesselRenderer: () => ({ draw() {} }),
    createSceneryRenderer: () => ({ draw() {} }),
    createOptions: () => ({ reducedEffects: true, vibrate() {} }),
    loadProgress: () => loadProgress(store),
    saveProgress: progress => saveProgress(progress, store)
  };
  runInNewContext(source, context, { filename: 'game.js' });
  const api = context.gameTest;
  function start(mission = 'escort') {
    elements['mission-select'].value = mission;
    elements.start.dispatch('click');
    const game = api.game;
    game.enemyTimer = game.chargeTimer = game.bossTimer = 1000;
    return game;
  }
  return { api, elements, touch, window, document, store, start };
}

function projectile(x, y, damage = 1) {
  return { x, y, w: 24, h: 5, speed: 0, damage, trailTimer: 1 };
}

test('escort succeeds on time, fails on convoy loss, and all missions fail on hull loss', () => {
  const h = setup();
  let g = h.start();
  g.elapsed = 54.99;
  h.api.update(0.02);
  assert.equal(h.api.state, 'over');
  assert.equal(h.elements['game-status'].textContent, 'MISSION COMPLETE');

  g = h.start();
  g.convoy = 1;
  g.elapsed = 54.99;
  g.enemies.push({ x: -100, y: 150, w: 90, h: 28, speed: 0, phase: 0, behavior: 'patrol', health: 1 });
  h.api.update(0.02);
  assert.equal(h.elements['game-status'].textContent, 'MISSION FAILED');
  assert.match(h.elements['overlay-copy'].textContent, /convoy was lost/);

  for (const mission of ['escort', 'minefield', 'deep']) {
    g = h.start(mission);
    g.player.health = 20;
    g.charges.push({ x: g.player.x, y: g.player.y, w: 18, h: 18, speed: 0 });
    h.api.update(0.01);
    assert.equal(h.elements['game-status'].textContent, 'MISSION FAILED', mission);
  }
});

test('sonar reveals mines temporarily, allowing clearance and mission completion', () => {
  const h = setup();
  const g = h.start('minefield');
  g.mines = [{ x: 350, y: 285, w: 26, h: 26 }];
  g.torpedoes.push(projectile(350, 285));
  h.api.update(0.01);
  assert.equal(g.minesCleared, 0);
  h.elements.sonar.dispatch('click');
  assert.equal(h.elements.sonar.disabled, true);
  h.api.update(0.01);
  assert.equal(g.minesCleared, 1);
  assert.equal(g.score, 75);

  g.sonarTimer = 0;
  g.minesCleared = 7;
  g.mines.push({ x: 350, y: 285, w: 26, h: 26 });
  g.torpedoes.push(projectile(350, 285));
  h.api.update(0.01);
  assert.equal(h.api.state, 'playing');
  g.sonarCooldown = 0;
  h.elements.sonar.dispatch('click');
  h.api.update(0.01);
  assert.equal(h.elements['game-status'].textContent, 'MISSION COMPLETE');
});

test('decoys are limited, redirect charges and absorb a charge on contact', () => {
  const h = setup();
  const g = h.start();
  h.elements.decoy.dispatch('click');
  const decoy = g.decoys[0];
  const charge = { x: decoy.x - 100, y: decoy.y - 100, w: 18, h: 18, speed: 0 };
  g.charges.push(charge);
  h.api.update(0.05);
  assert.ok(charge.x > decoy.x - 100);
  charge.x = decoy.x;
  charge.y = decoy.y;
  h.api.update(0.01);
  assert.equal(g.charges.length, 0);
  assert.equal(g.player.health, 100);
  h.elements.decoy.dispatch('click');
  h.elements.decoy.dispatch('click');
  h.elements.decoy.dispatch('click');
  assert.equal(g.decoyCount, 0);
  assert.equal(g.decoys.length, 3);
  assert.equal(h.elements.decoy.disabled, true);
});

test('torpedo tradeoffs damage a boss and deep victory requires a boss kill', () => {
  const h = setup();
  const g = h.start('deep');
  const boss = { x: 350, y: 285, w: 150, h: 44, speed: 0, health: 6, phase: 0, behavior: 'boss', attackTimer: 100 };
  g.enemies.push(boss);
  h.window.dispatch('keydown', { code: 'Space', target: null });
  h.api.update(0.01);
  const standard = g.torpedoes[0];
  const standardReload = g.fireTimer;
  assert.equal(standard.speed, 430);
  standard.x = boss.x;
  h.api.update(0.01);
  assert.equal(boss.health, 5);
  h.elements['torpedo-select'].value = 'heavy';
  g.fireTimer = 0;
  h.api.update(0.01);
  const heavy = g.torpedoes[0];
  assert.equal(heavy.speed, 275);
  assert.ok(g.fireTimer > standardReload);
  heavy.x = boss.x;
  h.api.update(0.01);
  assert.equal(boss.health, 2);
  h.window.dispatch('keyup', { code: 'Space' });
  g.kills = 15;
  h.api.update(0.01);
  assert.equal(h.api.state, 'playing');
  g.torpedoes.push(projectile(boss.x, boss.y + 10, 3));
  h.api.update(0.01);
  assert.equal(g.bossesSunk, 1);
  assert.equal(h.elements['game-status'].textContent, 'MISSION COMPLETE');
});

test('kill milestones preserve legacy unlocks without changing the campaign vessel', () => {
  const store = storage();
  const h = setup(store);
  let g = h.start();
  g.kills = 4;
  g.enemies.push({ x: 350, y: 285, w: 90, h: 28, speed: 0, health: 1, phase: 0, behavior: 'patrol' });
  g.torpedoes.push(projectile(350, 285));
  h.api.update(0.01);
  assert.equal(loadProgress(store).unlockedEra, 1);
  assert.match(h.elements.vessel.innerHTML, /SARGO/);
  g.player.health = 20;
  g.charges.push({ x: g.player.x, y: g.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  g = h.start();
  g.kills = 5;
  h.api.update(0.01);
  assert.match(h.elements.vessel.innerHTML, /SARGO/);
  g.player.health = 20;
  g.charges.push({ x: g.player.x, y: g.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  assert.equal(loadProgress(store).unlockedEra, 1);
});

test('touch start, movement and fire use pointer controls and release correctly', () => {
  const h = setup();
  const g = h.start();
  assert.equal(h.elements.overlay.hidden, true);
  assert.equal(h.elements['mission-select'].disabled, true);
  const x = g.player.x;
  h.touch.ArrowRight.dispatch('pointerdown');
  assert.equal(h.touch.ArrowRight.captured, 1);
  h.api.update(0.05);
  assert.ok(g.player.x > x);
  h.touch.ArrowRight.dispatch('pointercancel');
  const stopped = g.player.x;
  h.api.update(0.05);
  assert.equal(g.player.x, stopped);
  h.touch.Space.dispatch('pointerdown');
  h.api.update(0.01);
  assert.equal(g.torpedoes.length, 1);
  h.touch.Space.dispatch('lostpointercapture');
  g.fireTimer = 0;
  h.api.update(0.01);
  assert.equal(g.torpedoes.length, 1);
});

test('pointer controls release gameplay keys without removing keyboard activation focus', () => {
  const h = setup();
  const g = h.start();
  for (const id of ['pause', 'sound-toggle', 'fullscreen', 'sonar', 'decoy']) {
    const button = h.elements[id];
    button.focus();
    button.dispatch('click', { detail: 1 });
    if (id === 'pause') button.dispatch('click', { detail: 1 });
    assert.equal(h.document.activeElement, null, `${id} pointer focus`);
    const before = g.player.x;
    h.window.dispatch('keydown', { code: 'ArrowRight', target: h.document.activeElement });
    h.api.update(0.05);
    h.window.dispatch('keyup', { code: 'ArrowRight' });
    assert.ok(g.player.x > before, `${id} keyboard movement`);

    button.focus();
    button.dispatch('click', { detail: 0 });
    assert.equal(h.document.activeElement, button, `${id} keyboard focus`);
    if (id === 'pause') button.dispatch('click', { detail: 0 });
    const stopped = g.player.x;
    h.window.dispatch('keydown', { code: 'ArrowRight', target: button });
    h.api.update(0.05);
    assert.equal(g.player.x, stopped, `${id} focused button must ignore gameplay keys`);
    button.blur();
  }
});
