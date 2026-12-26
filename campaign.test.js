import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { ERAS, clamp, eraForKills, overlaps, CAMPAIGNS, MISSION_IDS, MEDALS, serviceRank, campaignUnlocked, missionUnlocked } from './core.js';
import { loadProgress, saveProgress } from './progress.js';

const source = readFileSync(new URL('./game.js', import.meta.url), 'utf8')
  .replace(/^import .* from .*;\s*$/gm, '')
  + '\nglobalThis.api = { update, draw, get game() { return game; }, get state() { return state; } };';

class Element {
  constructor() { this.listeners = {}; this.style = {}; this.dataset = {}; this.children = []; this.value = ''; }
  addEventListener(type, callback) { (this.listeners[type] ||= []).push(callback); }
  dispatch(type, data = {}) { for (const listener of this.listeners[type] || []) listener({ target: this, preventDefault() {}, ...data }); }
  replaceChildren(...children) { this.children = children; }
  append(...children) { this.children.push(...children); }
  showModal() { this.open = true; }
  close() { this.open = false; }
  getContext() { return {}; }
  querySelectorAll() { return this.children; }
  setAttribute() {}
  focus() {}
  blur() {}
  closest() { return null; }
}

function setup(store, random = Math.random) {
  store ||= { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  const ids = ['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay', 'overlay-title', 'overlay-copy', 'start',
    'game-status', 'era-status', 'notice', 'mission-select', 'boat-select', 'torpedo-select', 'objective', 'tools-status',
    'campaign-select', 'sonar', 'decoy', 'ability', 'best-score', 'campaign-map', 'campaign-story', 'service-record', 'archive-open',
    'archive-dialog', 'archive-close', 'archive-list', 'threat-status', 'upgrade-shop', 'credits', 'high-scores',
    'achievements', 'game', 'pause', 'sound-toggle', 'install'];
  const elements = Object.fromEntries(ids.map(id => [id, new Element()]));
  elements.game.width = 960;
  elements.game.height = 540;
  const drawingOperations = [];
  const drawingContext = new Proxy({
    createLinearGradient: () => { drawingOperations.push('gradient'); return { addColorStop() {} }; },
    createRadialGradient: () => { drawingOperations.push('radialGradient'); return { addColorStop() {} }; }
  }, {
    get(target, key) { return key in target ? target[key] : () => { drawingOperations.push(key); }; }
  });
  elements.game.getContext = () => drawingContext;
  elements['campaign-select'].value = 'ww2';
  elements['campaign-select'].options = CAMPAIGNS.map(campaign => ({ value: campaign.id }));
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
  const math = Object.create(Math);
  math.random = random;
  const artwork = [];
  const visualOptions = { reducedEffects: true, vibrate() {} };
  const context = {
    ERAS, clamp, eraForKills, overlaps, CAMPAIGNS, MISSION_IDS, MEDALS, serviceRank, campaignUnlocked, missionUnlocked, Element, window, document, navigator: {}, requestAnimationFrame() {},
    Math: math,
    createSoundSystem: () => audio, createOptions: () => visualOptions,
    createVesselRenderer: () => ({ draw(_ctx, _x, _y, _w, _h, name, friendly) { artwork.push({ name, friendly }); } }),
    createSceneryRenderer: () => ({ draw() {} }),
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
  return { api: context.api, elements, buttons, store, window, start, artwork, drawingOperations, visualOptions };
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
  assert.match(h.elements['campaign-story'].textContent, /coastal approach/);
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
  const store = { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  saveProgress({ completedMissions: ['escort', 'minefield', 'deep'] }, store);
  const h = setup(store);
  const game = h.start('volcanic');
  game.bossTimer = 0;
  h.api.update(0.01);
  const boss = game.enemies[0];
  assert.equal(boss.pattern, 'volcanic');
  assert.equal(boss.health, 10);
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

test('four generations unlock in order, keep individual ranks and medals, and survive reload', () => {
  const h = setup();
  assert.equal(h.elements['campaign-select'].options[1].disabled, true);
  h.elements['mission-select'].value = 'minefield';
  h.elements.start.dispatch('click');
  assert.equal(h.api.state, 'ready');
  assert.match(h.elements.notice.textContent, /PREVIOUS MISSION/);

  for (const [index, campaign] of CAMPAIGNS.entries()) {
    h.elements['campaign-select'].value = campaign.id;
    h.elements['campaign-select'].dispatch('change');
    assert.match(h.elements['campaign-story'].textContent, new RegExp(campaign.commander.split(' ')[0]));
    for (const mission of MISSION_IDS) {
      const game = h.start(mission);
      assert.equal(game.campaign, index);
      if (mission === 'escort') game.elapsed = campaign.goals.escort;
      if (mission === 'minefield') game.minesCleared = campaign.goals.minefield;
      if (mission === 'deep') { game.kills = campaign.goals.deep; game.bossesSunk = 1; }
      if (mission === 'volcanic') game.salvageCollected = campaign.goals.volcanic;
      h.api.update(0.01);
      assert.equal(h.api.state, 'over');
      assert.match(h.elements['game-status'].textContent, /COMPLETE/);
    }
    if (index < CAMPAIGNS.length - 1) {
      assert.equal(h.elements['campaign-select'].options[index + 1].disabled, false);
      assert.match(h.elements['overlay-copy'].textContent, /inherits the family log/);
    }
  }
  const saved = loadProgress(h.store);
  assert.equal(saved.service.missions.length, 16);
  for (const campaign of CAMPAIGNS) {
    assert.ok(saved.service.medals.includes(`${campaign.id}/victory`));
    assert.ok(saved.service.medals.includes(`${campaign.id}/unscathed`));
    assert.ok(saved.service.medals.includes(`${campaign.id}/protector`));
    assert.ok(saved.service.medals.includes(`${campaign.id}/hunter`));
    assert.ok(saved.service.medals.includes(`${campaign.id}/collector`));
  }
  const restored = setup(h.store);
  assert.equal(restored.elements['campaign-select'].options[3].disabled, false);
  assert.ok(restored.elements['service-record'].children.every(entry => entry.textContent.includes('Commander')));
  const game = restored.start('escort');
  game.elapsed = 55;
  restored.api.update(0.01);
  assert.equal(loadProgress(h.store).service.missions.length, 16);
  assert.equal(loadProgress(h.store).service.medals.length, 20);
});

test('failed patrols do not earn service progress and damage disqualifies the untouched medal', () => {
  const h = setup();
  let game = h.start();
  game.player.health = 20;
  game.charges.push({ x: game.player.x, y: game.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  assert.deepEqual(loadProgress(h.store).service, { missions: [], medals: [] });
  game = h.start();
  game.charges.push({ x: game.player.x, y: game.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  game.player.health = 100;
  game.elapsed = 55;
  h.api.update(0.01);
  const service = loadProgress(h.store).service;
  assert.deepEqual(service.missions, ['ww2/escort']);
  assert.ok(service.medals.includes('ww2/protector'));
  assert.ok(!service.medals.includes('ww2/unscathed'));
  assert.match(h.elements['overlay-copy'].textContent, /Promoted to Lieutenant Junior Grade/);
});

test('era abilities have distinct effects, expire, and respect their cooldowns', () => {
  const store = { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  saveProgress({ service: { missions: CAMPAIGNS.slice(0, 3).flatMap(campaign => MISSION_IDS.map(id => `${campaign.id}/${id}`)) } }, store);
  const h = setup(store);
  let game = h.start();
  game.chargeTimer = 0;
  h.elements.ability.dispatch('click');
  h.window.dispatch('keydown', { code: 'ArrowRight', target: null });
  const x = game.player.x;
  h.api.update(0.1);
  assert.equal(game.charges.length, 0);
  assert.equal(game.player.x - x, 10.5);
  const cooldown = game.abilityCooldown;
  h.elements.ability.dispatch('click');
  assert.equal(game.abilityCooldown, cooldown);
  h.window.dispatch('keyup', { code: 'ArrowRight' });
  h.api.update(5.8);
  h.api.update(0.11);
  assert.equal(game.abilityTimer, 0);
  assert.equal(game.charges.length, 1);

  h.elements['campaign-select'].value = 'coldwar';
  game.player.health = 0;
  game.charges.push({ x: game.player.x, y: game.player.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  h.elements['campaign-select'].dispatch('change');
  game = h.start();
  h.elements.ability.dispatch('click');
  h.window.dispatch('keydown', { code: 'ArrowRight', target: null });
  const coldX = game.player.x;
  h.api.update(0.1);
  assert.ok(Math.abs(game.player.x - coldX - 245 * 1.7 * 0.1) < 0.001);
  h.window.dispatch('keyup', { code: 'ArrowRight' });
  game.elapsed = 60;
  h.api.update(0.01);

  h.elements['campaign-select'].value = 'modern';
  h.elements['campaign-select'].dispatch('change');
  game = h.start('minefield');
  game.mines = [{ x: 350, y: 285, w: 26, h: 26 }];
  game.torpedoes.push({ x: 350, y: 285, w: 24, h: 5, speed: 0, damage: 1, trailTimer: 1 });
  h.elements.ability.dispatch('click');
  h.api.update(0.01);
  assert.equal(game.minesCleared, 1);
  game.minesCleared = CAMPAIGNS[2].goals.minefield;
  h.api.update(0.01);

  h.elements['campaign-select'].value = 'future';
  h.elements['campaign-select'].dispatch('change');
  game = h.start();
  h.window.dispatch('keydown', { code: 'KeyF', target: null });
  assert.ok(game.drone);
  const playerX = game.player.x;
  const droneX = game.drone.x;
  h.window.dispatch('keydown', { code: 'ArrowRight', target: null });
  h.api.update(0.1);
  assert.equal(game.player.x, playerX);
  assert.ok(game.drone.x > droneX);
  h.window.dispatch('keyup', { code: 'ArrowRight' });
  const drone = game.drone;
  game.charges.push({ x: drone.x, y: drone.y, w: 18, h: 18, speed: 0 });
  h.api.update(0.01);
  assert.equal(game.drone, null);
  assert.equal(game.charges.length, 0);
  assert.equal(game.player.health, 100);
  assert.ok(game.abilityCooldown > 0);
});

test('archive lists all eras, both fleets, source links, and mission availability', () => {
  const h = setup();
  h.elements['archive-open'].dispatch('click');
  assert.equal(h.elements['archive-dialog'].open, true);
  const sections = h.elements['archive-list'].children;
  assert.equal(sections.length, 4);
  for (const section of sections) assert.equal(section.children.length, 5);
  const first = sections[0].children[1];
  assert.match(first.children[0].textContent, /1939.*AVAILABLE/);
  assert.match(first.children[1].textContent, /SARGO/);
  assert.match(first.children[2].textContent, /TYPE VIIB/);
  assert.match(first.children[1].children[0].href, /^https:/);
  assert.equal(first.children[1].children[1].width, 300);
  assert.deepEqual(h.artwork.slice(0, 2), [
    { name: 'SARGO CLASS', friendly: true },
    { name: 'TYPE VIIB', friendly: false }
  ]);
  assert.ok(h.artwork.some(item => item.name === 'TYPE XXI' && !item.friendly));
  assert.ok(h.artwork.some(item => item.name === 'SSN 989 ABYSSAL' && item.friendly));
  assert.match(sections[0].children[4].children[3].textContent, /TYPE XXI/);
  assert.match(sections[3].children[0].textContent, /FICTIONAL/);
  const last = sections[3].children[4];
  assert.match(last.children[0].textContent, /LOCKED/);
  assert.match(last.children[1].textContent, /SSN 989/);
  assert.match(last.children[3].textContent, /QUANTUM PULSE/);
  h.elements['archive-close'].dispatch('click');
  assert.equal(h.elements['archive-dialog'].open, false);
});

test('gameplay draws the mission vessel and assigned opponents while leaving drones separate', () => {
  const h = setup();
  const game = h.start();
  game.mission = 'volcanic';
  game.enemies = [
    { x: 400, y: 200, w: 90, h: 28, behavior: 'patrol', vessel: 'TYPE VIIC/41' },
    { x: 600, y: 200, w: 150, h: 44, behavior: 'boss', vessel: 'TYPE XXI', health: 5, maxHealth: 5 },
    { x: 700, y: 200, w: 50, h: 20, behavior: 'drone', vessel: 'AUTONOMOUS DRONE' }
  ];
  h.api.draw();
  assert.deepEqual(h.artwork, [
    { name: 'TYPE VIIC/41', friendly: false },
    { name: 'TYPE XXI', friendly: false },
    { name: 'TENCH CLASS', friendly: true }
  ]);
});

test('mission scenery and combat objects render without changing gameplay, including reduced effects and hidden mines', () => {
  const h = setup();
  const game = h.start();
  game.enemies = [{ x: 700, y: 200, w: 50, h: 20, behavior: 'drone' }];
  game.mines = [{ x: 350, y: 285, w: 26, h: 26 }];
  game.torpedoes = [{ x: 200, y: 180, w: 24, h: 5 }];
  game.charges = [{ x: 400, y: 180, w: 18, h: 18 }];
  game.salvage = [{ x: 500, y: 300, w: 24, h: 20 }];
  for (const mission of MISSION_IDS) {
    game.mission = mission;
    const before = JSON.stringify(game);
    h.drawingOperations.length = 0;
    h.api.draw();
    assert.equal(JSON.stringify(game), before, mission);
    assert.equal(h.drawingOperations.filter(op => op === 'save').length, h.drawingOperations.filter(op => op === 'restore').length);
  }
  game.mission = 'minefield';
  game.sonarTimer = 0;
  h.drawingOperations.length = 0;
  h.api.draw();
  const hiddenGradients = h.drawingOperations.filter(op => op === 'gradient').length;
  const reducedArcs = h.drawingOperations.filter(op => op === 'arc').length;
  game.sonarTimer = 1;
  h.drawingOperations.length = 0;
  h.api.draw();
  assert.equal(h.drawingOperations.filter(op => op === 'gradient').length, hiddenGradients + 1);
  game.sonarTimer = 0;
  h.visualOptions.reducedEffects = false;
  game.rings = [{ x: 200, y: 200, radius: 25, life: 0.3, maxLife: 0.55 }];
  game.particles = [
    { x: 200, y: 200, life: 0.5, size: 5, color: '#b8a58a', kind: 'silt' },
    { x: 200, y: 200, life: 0.5, size: 3, color: '#a6b0a1', kind: 'debris' }
  ];
  h.drawingOperations.length = 0;
  h.api.draw();
  assert.ok(h.drawingOperations.filter(op => op === 'arc').length > reducedArcs);
  assert.equal(h.drawingOperations.filter(op => op === 'radialGradient').length, 2);
});

test('each mission uses its assigned player and enemy classes and increasingly capable opponents', () => {
  const store = { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  saveProgress({ service: { missions: CAMPAIGNS.flatMap(campaign => MISSION_IDS.map(id => `${campaign.id}/${id}`)) } }, store);
  for (const campaign of CAMPAIGNS) {
    let previousSpeed = 0;
    for (const [index, stage] of campaign.fleet.entries()) {
      const h = setup(store, () => 0);
      h.elements['campaign-select'].value = campaign.id;
      h.elements['campaign-select'].dispatch('change');
      const game = h.start(MISSION_IDS[index]);
      assert.match(h.elements.vessel.innerHTML, new RegExp(stage.player.name));
      assert.match(h.elements['threat-status'].textContent, new RegExp(stage.enemy.name));
      game.enemyTimer = 0;
      game.bossTimer = 0;
      h.api.update(0.01);
      assert.equal(game.enemies[0].vessel, stage.enemy.name);
      assert.equal(game.enemies[1].vessel, (stage.boss || stage.enemy).name);
      assert.ok(game.enemies[0].speed > previousSpeed);
      assert.equal(game.enemies[0].health, 1 + Math.floor(index / 2));
      assert.equal(game.enemies[1].health, (index === 3 ? 9 : 6) + Math.floor(index / 2));
      previousSpeed = game.enemies[0].speed;
      const before = game.player.x;
      h.window.dispatch('keydown', { code: 'ArrowRight', target: null });
      h.api.update(0.01);
      assert.ok(Math.abs(game.player.x - before - stage.speed * 0.01) < 0.001);
      h.window.dispatch('keydown', { code: 'Space', target: null });
      h.api.update(0.01);
      assert.equal(game.fireTimer, stage.reload);
    }
  }
  assert.match(CAMPAIGNS[3].fleet[3].player.name, /SSN 989/);
  assert.ok(CAMPAIGNS.flatMap(campaign => campaign.fleet).slice(0, -1).every(stage => !stage.player.name.includes('SSN 989')));
});

test('SSN 989 quantum pulse intercepts charges and damages each nearby hostile once', () => {
  const store = { data: new Map(), getItem(key) { return this.data.get(key) ?? null; }, setItem(key, value) { this.data.set(key, value); } };
  saveProgress({ service: { missions: CAMPAIGNS.flatMap(campaign => MISSION_IDS.map(id => `${campaign.id}/${id}`)) } }, store);
  const h = setup(store);
  h.elements['campaign-select'].value = 'future';
  h.elements['campaign-select'].dispatch('change');
  const game = h.start('volcanic');
  assert.match(h.elements.ability.textContent, /QUANTUM PULSE/);
  const enemy = { x: 280, y: 290, w: 30, h: 20, speed: 0, health: 5, phase: 0, behavior: 'patrol' };
  const boss = { x: 350, y: 290, w: 60, h: 20, speed: 0, health: 3, phase: 0, behavior: 'boss', attackTimer: 100 };
  const distant = { x: 650, y: 290, w: 30, h: 20, speed: 0, health: 5, phase: 0, behavior: 'patrol' };
  game.enemies.push(enemy, boss, distant);
  game.charges.push({ x: 240, y: 290, w: 18, h: 18, speed: 0 });
  h.elements.ability.dispatch('click');
  assert.equal(game.drone, null);
  h.api.update(0.35);
  assert.equal(game.charges.length, 0);
  assert.equal(game.player.health, 100);
  assert.equal(enemy.health, 2);
  assert.equal(boss.health, 3);
  h.api.update(0.3);
  assert.equal(game.bossesSunk, 1);
  assert.equal(game.score, 500);
  h.api.update(0.55);
  assert.equal(enemy.health, 2);
  assert.equal(distant.health, 5);
  assert.equal(game.pulses.length, 0);
  assert.ok(game.abilityCooldown > 0);
});
