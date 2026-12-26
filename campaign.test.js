import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { ERAS, clamp, eraForKills, overlaps } from './core.js';
import { loadProgress, saveProgress } from './progress.js';

const source = readFileSync(new URL('./game.js', import.meta.url), 'utf8')
  .replace(/^import .* from .*;\s*$/gm, '')
  + '\nglobalThis.api = { update, get game() { return game; }, get state() { return state; } };';

class Element {
  constructor() { this.listeners = {}; this.style = {}; this.dataset = {}; this.children = []; this.value = ''; }
  addEventListener(type, callback) { (this.listeners[type] ||= []).push(callback); }
  dispatch(type, data = {}) { for (const listener of this.listeners[type] || []) listener({ target: this, preventDefault() {}, ...data }); }
  replaceChildren(...children) { this.children = children; }
  querySelectorAll() { return this.children; }
  setAttribute() {}
  focus() {}
  blur() {}
  closest() { return null; }
}

function setup(store) {
  store ||= { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  const ids = ['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay', 'overlay-title', 'overlay-copy', 'start',
    'game-status', 'era-status', 'notice', 'mission-select', 'boat-select', 'torpedo-select', 'objective', 'tools-status',
    'sonar', 'decoy', 'best-score', 'campaign-map', 'campaign-story', 'upgrade-shop', 'credits', 'high-scores',
    'achievements', 'game', 'pause', 'sound-toggle', 'install'];
  const elements = Object.fromEntries(ids.map(id => [id, new Element()]));
  elements.game.width = 960;
  elements.game.height = 540;
  elements.game.getContext = () => ({});
  elements['mission-select'].value = 'escort';
  elements['mission-select'].options = ['escort', 'minefield', 'deep', 'volcanic'].map(value => ({ value }));
  elements['torpedo-select'].value = 'standard';
  const buttons = Object.fromEntries(['hull', 'sonar', 'torpedo'].map(id => {
    const button = new Element();
    button.dataset.upgrade = id;
    return [id, button];
  }));
  elements['upgrade-shop'].children = Object.values(buttons);
  const window = new Element();
  const document = {
    getElementById: id => elements[id],
    querySelector: selector => elements[selector.slice(1)],
    querySelectorAll: () => [],
    createElement: () => new Element()
  };
  const audio = { start: async () => {}, setPaused() {}, shot() {}, ping() {}, damage() {}, explosion() {}, unlock() {}, toggle: () => false };
  const context = {
    ERAS, clamp, eraForKills, overlaps, Element, window, document, navigator: {}, requestAnimationFrame() {},
    createSoundSystem: () => audio, createOptions: () => ({ reducedEffects: true, vibrate() {} }),
    loadProgress: () => loadProgress(store), saveProgress: value => saveProgress(value, store)
  };
  runInNewContext(source, context);
  function start(mission = 'escort') {
    elements['mission-select'].value = mission;
    elements.start.dispatch('click');
    const game = context.api.game;
    game.enemyTimer = game.bossTimer = game.chargeTimer = 1000;
    return game;
  }
  return { api: context.api, elements, buttons, store, window, start };
}

test('campaign unlocks, awards credits and persists scores and achievements only once per ending', () => {
  const h = setup();
  assert.equal(h.elements['campaign-map'].children[1].disabled, true);
  assert.equal(h.elements['mission-select'].options[1].disabled, true);
  let game = h.start();
  assert.equal(h.elements['campaign-map'].children[0].disabled, true);
  game.elapsed = 55;
  game.score = 1200;
  h.api.update(0.01);
  let saved = loadProgress(h.store);
  assert.equal(saved.credits, 220);
  assert.equal(saved.campaignNode, 1);
  assert.deepEqual(saved.completedMissions, ['escort']);
  assert.ok(saved.achievements.includes('first_victory'));
  assert.ok(saved.achievements.includes('high_scorer'));
  assert.equal(saved.highScores[0].score, 1200);
  assert.equal(h.elements['campaign-map'].children[1].disabled, false);
  assert.equal(h.elements['mission-select'].options[1].disabled, false);
  h.api.update(0);
  assert.equal(loadProgress(h.store).credits, 220);
  h.elements['campaign-map'].children[1].dispatch('click');
  assert.equal(h.elements['mission-select'].value, 'minefield');
  assert.match(h.elements['campaign-story'].textContent, /coastal mines/);
  game = h.start('minefield');
  game.player.health = 20;
  game.charges.push({ x: game.player.x, y: game.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  saved = loadProgress(h.store);
  assert.equal(saved.credits, 220);
  assert.equal(saved.campaignNode, 1);
  assert.equal(setup(h.store).elements['mission-select'].options[1].disabled, false);
});

test('shop enforces costs and level cap, persists upgrades and affects gameplay', () => {
  const h = setup();
  h.buttons.hull.dispatch('click');
  assert.equal(loadProgress(h.store).upgrades.hull, 0);
  saveProgress({ credits: 1000 }, h.store);
  const loaded = setup(h.store);
  loaded.buttons.hull.dispatch('click');
  loaded.buttons.sonar.dispatch('click');
  loaded.buttons.torpedo.dispatch('click');
  loaded.buttons.torpedo.dispatch('click');
  loaded.buttons.torpedo.dispatch('click');
  loaded.buttons.torpedo.dispatch('click');
  const saved = loadProgress(h.store);
  assert.equal(saved.credits, 200);
  assert.deepEqual(saved.upgrades, { hull: 1, sonar: 1, torpedo: 3 });
  assert.equal(loaded.buttons.torpedo.disabled, true);
  const game = loaded.start();
  loaded.buttons.hull.dispatch('click');
  assert.equal(loadProgress(h.store).credits, 200);
  loaded.elements.sonar.dispatch('click');
  assert.equal(game.sonarCooldown, 7.5);
  loaded.window.dispatch('keydown', { code: 'Space', target: null });
  loaded.api.update(0.01);
  assert.equal(game.torpedoes[0].damage, 4);
  game.charges.push({ x: game.player.x, y: game.player.y, w: 18, h: 18, speed: 0 });
  loaded.api.update(0.01);
  assert.equal(game.player.health, 83);
  assert.equal(setup(h.store).buttons.torpedo.disabled, true);
});

test('volcanic salvage requires all capsules and its boss fires a two-charge pattern', () => {
  const h = setup();
  const game = h.start('volcanic');
  game.bossTimer = 0;
  h.api.update(0.01);
  const boss = game.enemies[0];
  assert.equal(boss.pattern, 'volcanic');
  assert.equal(boss.health, 9);
  boss.attackTimer = 0;
  h.api.update(0.01);
  assert.equal(game.charges.length, 2);
  for (const [index, item] of [...game.salvage].entries()) {
    game.player.x = item.x;
    game.player.y = item.y;
    h.api.update(0.01);
    assert.equal(game.salvageCollected, index + 1);
    assert.equal(h.api.state, index === 2 ? 'over' : 'playing');
  }
  const saved = loadProgress(h.store);
  assert.ok(saved.completedMissions.includes('volcanic'));
  assert.equal(saved.credits, 145);
  assert.match(h.elements['game-status'].textContent, /COMPLETE/);
});

test('campaign and boss commendations persist across sessions', () => {
  const h = setup();
  saveProgress({ campaignNode: 3, completedMissions: ['escort', 'minefield', 'deep'] }, h.store);
  const loaded = setup(h.store);
  const game = loaded.start('volcanic');
  game.bossesSunk = 1;
  game.salvageCollected = 3;
  loaded.api.update(0.01);
  const saved = loadProgress(h.store);
  assert.ok(saved.achievements.includes('boss_hunter'));
  assert.ok(saved.achievements.includes('campaign_complete'));
  assert.equal(saved.campaignNode, 3);
  const restored = setup(h.store);
  assert.ok(restored.elements.achievements.children.some(item => item.className === 'achievement' && /Campaign complete/.test(item.textContent)));
  assert.match(restored.elements['high-scores'].children[0].textContent, /VOLCANIC SALVAGE/);
});
