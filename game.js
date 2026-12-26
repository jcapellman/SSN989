import { clamp, eraForKills, overlaps, ERAS, CAMPAIGNS, MISSION_IDS, MEDALS, serviceRank, campaignUnlocked, missionUnlocked } from './core.js';
import { createSoundSystem } from './sound.js';
import { loadProgress, saveProgress } from './progress.js';
import { createOptions } from './options.js';

const canvas = document.querySelector('#game');
const ctx = canvas.getContext('2d');
const ui = Object.fromEntries(['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay', 'overlay-title', 'overlay-copy', 'start', 'game-status', 'era-status', 'notice', 'campaign-select', 'mission-select', 'torpedo-select', 'objective', 'threat-status', 'tools-status', 'sonar', 'decoy', 'ability', 'best-score', 'campaign-map', 'campaign-story', 'service-record', 'archive-open', 'archive-dialog', 'archive-close', 'archive-list', 'upgrade-shop', 'credits', 'high-scores', 'achievements'].map(id => [id, document.getElementById(id)]));
const W = canvas.width, H = canvas.height, surface = 75;
const keys = new Set();
let state = 'ready', lastTime = 0, clock = 0, game;
const audio = createSoundSystem();
const options = createOptions(audio);
const missions = {
  escort: { name: 'ARCTIC ESCORT', story: 'Protect the convoy and open a route to the coast.', colors: ['#9bbabd', '#497781', '#234c5a', '#102f40', '#071d2b'] },
  minefield: { name: 'COASTAL MINE CLEARANCE', story: 'Clear the coastal mines to reach deeper waters.', colors: ['#a6aa83', '#5a795f', '#315a50', '#193e3b', '#0a252b'] },
  deep: { name: 'DEEP-OCEAN COMBAT', story: 'Defeat the deep-ocean fleet and its flagship.', colors: ['#687a9a', '#344d70', '#1d3459', '#101f3c', '#060f24'] },
  volcanic: { name: 'VOLCANIC SALVAGE', story: 'Recover three lost research capsules from volcanic waters.', colors: ['#af8b77', '#805c50', '#563c3d', '#302b37', '#171924'] }
};
const torpedoTypes = {
  standard: { speed: 430, damage: 1, reload: 1 },
  heavy: { speed: 275, damage: 3, reload: 2.4 }
};
const missionIds = MISSION_IDS;
const upgradeNames = ['hull', 'sonar', 'torpedo'];
const upgradeDescriptions = { hull: 'less damage', sonar: 'faster cooldown', torpedo: 'more damage' };
const upgradeLevel = id => Math.min(3, progress.upgrades[id]);
const achievementNames = {
  first_victory: 'First victory',
  boss_hunter: 'Boss hunter',
  campaign_complete: 'Campaign complete',
  high_scorer: 'High scorer'
};
function withDefaults(saved) {
  return {
    credits: 0, completedMissions: [], achievements: [], campaignNode: 0, highScores: [],
    ...saved, upgrades: { hull: 0, sonar: 0, torpedo: 0, ...saved?.upgrades }
  };
}
let progress = withDefaults(loadProgress());

function renderCampaign() {
  const active = state === 'playing' || state === 'paused';
  const campaignIndex = selectedCampaignIndex();
  const campaign = CAMPAIGNS[campaignIndex];
  const selected = missions[ui['mission-select']?.value] ? ui['mission-select'].value : 'escort';
  if (ui['campaign-select']?.options) {
    for (const [index, option] of Array.from(ui['campaign-select'].options).entries()) {
      option.disabled = !campaignUnlocked(progress.service, index);
    }
    ui['campaign-select'].disabled = active;
  }
  if (ui['mission-select']?.options) {
    for (const option of ui['mission-select'].options) {
      const index = missionIds.indexOf(option.value);
      if (index >= 0) option.disabled = !missionUnlocked(progress.service, campaign.id, index);
    }
  }
  if (ui['campaign-map']) {
    ui['campaign-map'].replaceChildren(...missionIds.map((id, index) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.dataset.mission = id;
      const completed = progress.service.missions.includes(`${campaign.id}/${id}`);
      const unlocked = missionUnlocked(progress.service, campaign.id, index);
      button.className = `campaign-node ${unlocked ? 'unlocked' : 'locked'}${completed ? ' completed' : ''}${id === selected ? ' current' : ''}`;
      const icon = document.createElement('span');
      icon.className = 'node-icon';
      icon.textContent = completed ? '✓' : String(index + 1);
      const label = document.createElement('span');
      label.textContent = `${missions[id].name}${unlocked ? '' : ' — LOCKED'}`;
      button.replaceChildren(icon, label);
      button.disabled = active || !unlocked;
      button.setAttribute('aria-pressed', String(id === selected));
      button.addEventListener('click', () => {
        if (state === 'playing' || state === 'paused' || !missionUnlocked(progress.service, campaign.id, index)) return;
        if (ui['mission-select']) ui['mission-select'].value = id;
        reset();
        renderCampaign();
      });
      return button;
    }));
  }
  if (ui['campaign-story']) {
    const stage = campaign.fleet[missionIds.indexOf(selected)];
    const ability = stage.ability || { name: campaign.ability, description: campaign.abilityDescription };
    ui['campaign-story'].textContent = `${campaign.story} ${stage.year}: ${campaign.missions[missionIds.indexOf(selected)]} ${stage.player.name} vs ${stage.enemy.name}${stage.boss ? `; rare boss ${stage.boss.name}` : ''}. ${ability.name}: ${ability.description}`;
  }
  if (ui['service-record']) {
    ui['service-record'].replaceChildren(...CAMPAIGNS.map((entry, index) => {
      const record = document.createElement('div');
      const completed = missionIds.filter(id => progress.service.missions.includes(`${entry.id}/${id}`)).length;
      const medals = Object.entries(MEDALS).filter(([id]) => progress.service.medals.includes(`${entry.id}/${id}`)).map(([, name]) => name);
      record.className = 'service-entry';
      record.textContent = campaignUnlocked(progress.service, index)
        ? `${entry.name} · ${serviceRank(completed)} ${entry.commander} (${entry.relationship}) · ${completed}/4 missions · ${medals.length ? medals.join(', ') : 'No medals yet'}`
        : `${entry.name} · LOCKED`;
      return record;
    }));
  }
  if (ui.credits) ui.credits.textContent = String(progress.credits);
  for (const button of ui['upgrade-shop']?.querySelectorAll?.('[data-upgrade]') || []) {
    const id = button.dataset.upgrade;
    if (!upgradeNames.includes(id)) continue;
    const level = upgradeLevel(id);
    const cost = (level + 1) * 100;
    button.textContent = `${id.toUpperCase()} ${level}/3 (${upgradeDescriptions[id]})${level >= 3 ? ' — MAX' : ` — ${cost} CREDITS`}`;
    button.disabled = active || level >= 3 || progress.credits < cost;
  }
  if (ui['high-scores']) ui['high-scores'].replaceChildren(...progress.highScores.map(entry => {
    const item = document.createElement('li');
    const [campaignId, missionId] = entry.mission.split('/');
    const campaign = CAMPAIGNS.find(item => item.id === campaignId);
    item.textContent = `${entry.score} — ${campaign ? `${campaign.name} / ${missions[missionId]?.name || missionId}` : missions[entry.mission]?.name || entry.mission} — ${entry.when}`;
    return item;
  }));
  if (ui.achievements) ui.achievements.replaceChildren(...Object.entries(achievementNames).map(([id, name]) => {
    const item = document.createElement('span');
    item.className = progress.achievements.includes(id) ? 'achievement' : '';
    item.textContent = `${progress.achievements.includes(id) ? '✓' : '○'} ${name}`;
    return item;
  }));
}

function selectedCampaignIndex() {
  const index = CAMPAIGNS.findIndex(campaign => campaign.id === ui['campaign-select']?.value);
  return index < 0 || !campaignUnlocked(progress.service, index) ? 0 : index;
}

function currentEra() {
  return CAMPAIGNS[game.campaign];
}

function currentStage() {
  return currentEra().fleet[missionIds.indexOf(game.mission)];
}

function currentAbility() {
  return currentStage().ability || { name: currentEra().ability, description: currentEra().abilityDescription };
}

function renderArchive() {
  if (!ui['archive-list']) return;
  ui['archive-list'].replaceChildren(...CAMPAIGNS.map((campaign, campaignIndex) => {
    const section = document.createElement('section');
    const heading = document.createElement('h3');
    heading.textContent = `${campaign.name} / ${campaign.years}${campaign.id === 'future' ? ' — FICTIONAL' : ''}`;
    const entries = campaign.fleet.map((stage, index) => {
      const article = document.createElement('article');
      const title = document.createElement('h4');
      const unlocked = campaignUnlocked(progress.service, campaignIndex) && missionUnlocked(progress.service, campaign.id, index);
      title.textContent = `${stage.year} · ${missions[missionIds[index]].name} · ${unlocked ? 'AVAILABLE' : 'LOCKED'}`;
      const parts = [title];
      for (const [label, vessel] of [['YOUR VESSEL', stage.player], ['OPPONENT', stage.enemy], ...(stage.boss ? [['RARE BOSS', stage.boss]] : [])]) {
        const paragraph = document.createElement('p');
        paragraph.textContent = `${label}: ${vessel.name} — ${vessel.detail}`;
        if (vessel.source) {
          const link = document.createElement('a');
          link.href = vessel.source;
          link.target = '_blank';
          link.rel = 'noopener noreferrer';
          link.textContent = ' Source';
          paragraph.append(link);
        }
        parts.push(paragraph);
      }
      if (stage.ability) {
        const paragraph = document.createElement('p');
        paragraph.textContent = `SPECIAL ABILITY: ${stage.ability.name} — ${stage.ability.description}`;
        parts.push(paragraph);
      }
      article.replaceChildren(...parts);
      return article;
    });
    section.replaceChildren(heading, ...entries);
    return section;
  }));
}

function persistProgress() {
  progress.bestScore = Math.max(progress.bestScore, game.score);
  progress = withDefaults(saveProgress(progress));
}

function reset() {
  const mission = missions[ui['mission-select']?.value] ? ui['mission-select'].value : 'escort';
  const campaign = selectedCampaignIndex();
  game = {
    player: { x: 155, y: 285, w: 105, h: 32, health: 100, invulnerable: 0 },
    mission, campaign, elapsed: 0, convoy: 3, minesCleared: 0, bossesSunk: 0, damageTaken: 0,
    enemies: [], torpedoes: [], charges: [], mines: [], decoys: [], particles: [], rings: [], pulses: [], salvage: [], salvageCollected: 0,
    kills: 0, score: 0, fireTimer: 0, enemyTimer: 1.5, chargeTimer: 4, bossTimer: 15,
    sonarTimer: 0, sonarCooldown: 0, decoyCount: 3, abilityTimer: 0, abilityCooldown: 0, drone: null,
    noticeTimer: 0, shake: 0, flash: 0
  };
  const goals = CAMPAIGNS[campaign].goals;
  if (mission === 'minefield') {
    for (let i = 0; i < goals.minefield; i++) game.mines.push({ x: 340 + (i % 4) * 145, y: 130 + Math.floor(i / 4) * 130 + (i % 2) * 35, w: 26, h: 26 });
  }
  if (mission === 'volcanic') {
    game.salvage = Array.from({ length: goals.volcanic }, (_, i) => ({ x: 350 + i * 460 / (goals.volcanic - 1), y: 145 + (i % 3) * 125, w: 25, h: 25 }));
  }
  updateHud();
}

function updateHud() {
  const era = currentEra();
  const stage = currentStage();
  ui.vessel.innerHTML = `${stage.player.name} <small> / ${stage.year}</small>`;
  ui.hull.style.width = `${game.player.health}%`;
  ui.health.textContent = `${game.player.health}%`;
  ui.kills.textContent = String(game.kills).padStart(2, '0');
  ui.score.textContent = String(game.score).padStart(6, '0');
  ui.depth.textContent = `DEPTH   ${Math.round((game.player.y - surface) * 0.7 + 35)} M`;
  ui['era-status'].textContent = era.name;
  if (ui.objective) {
    const objectives = {
      escort: `ESCORT: ${Math.max(0, Math.ceil(era.goals.escort - game.elapsed))}s · CONVOY ${game.convoy}/3`,
      minefield: `CLEAR MINES: ${game.minesCleared}/${era.goals.minefield} · SONAR REVEALS TARGETS`,
      deep: `DEEP COMBAT: ${game.kills}/${era.goals.deep} HOSTILES · BOSS ${game.bossesSunk >= 1 ? 'SUNK' : 'REQUIRED'}`,
      volcanic: `SALVAGE: ${game.salvageCollected}/${era.goals.volcanic} CAPSULES · TOUCH TO RECOVER`
    };
    ui.objective.textContent = objectives[game.mission];
  }
  if (ui['threat-status']) ui['threat-status'].textContent = `OPPONENT: ${stage.enemy.name}${stage.boss ? ` · BOSS: ${stage.boss.name}` : ''}`;
  if (ui['tools-status']) ui['tools-status'].textContent = `SONAR ${game.sonarCooldown > 0 ? `${Math.ceil(game.sonarCooldown)}s` : 'READY'} · DECOYS ${game.decoyCount} · ${ui['torpedo-select']?.value === 'heavy' ? 'HEAVY' : 'STANDARD'} TORPEDO`;
  if (ui.sonar) ui.sonar.disabled = state !== 'playing' || game.sonarCooldown > 0;
  if (ui.decoy) ui.decoy.disabled = state !== 'playing' || game.decoyCount <= 0;
  if (ui.ability) {
    const ability = currentAbility();
    ui.ability.disabled = state !== 'playing' || game.abilityCooldown > 0;
    const status = game.abilityTimer > 0 ? `ACTIVE ${Math.ceil(game.abilityTimer)}s`
      : game.abilityCooldown > 0 ? `${Math.ceil(game.abilityCooldown)}s` : '[F]';
    ui.ability.textContent = `${ability.name} ${status}`;
    ui.ability.title = ability.description;
  }
  if (ui['mission-select']) ui['mission-select'].disabled = state === 'playing' || state === 'paused';
  if (ui['best-score']) ui['best-score'].textContent = String(progress.bestScore).padStart(6, '0');
}

function start() {
  const campaign = CAMPAIGNS[selectedCampaignIndex()];
  const missionIndex = missionIds.indexOf(ui['mission-select']?.value);
  if (missionIndex < 0 || !missionUnlocked(progress.service, campaign.id, missionIndex)) {
    ui.notice.textContent = 'COMPLETE THE PREVIOUS MISSION FIRST';
    return;
  }
  reset();
  audio.start().catch(() => {});
  audio.setPaused(false);
  keys.clear();
  state = 'playing';
  ui.overlay.hidden = true;
  ui['game-status'].textContent = 'PATROL IN PROGRESS';
  ui.notice.textContent = '';
  lastTime = 0;
  updateHud();
  renderCampaign();
}

function end(success = false, reason = 'Your vessel was lost at sea.') {
  if (state !== 'playing') return;
  state = 'over';
  const campaign = currentEra();
  const previousRank = serviceRank(missionIds.filter(id => progress.service.missions.includes(`${campaign.id}/${id}`)).length);
  const nextCampaign = CAMPAIGNS[game.campaign + 1];
  const nextWasUnlocked = nextCampaign && campaignUnlocked(progress.service, game.campaign + 1);
  const newMedals = [];
  if (success) {
    progress.credits += 100 + Math.floor(game.score / 10);
    if (!progress.completedMissions.includes(game.mission)) progress.completedMissions.push(game.mission);
    progress.campaignNode = Math.max(progress.campaignNode, Math.min(missionIds.indexOf(game.mission) + 1, missionIds.length - 1));
    const mission = `${campaign.id}/${game.mission}`;
    if (!progress.service.missions.includes(mission)) progress.service.missions.push(mission);
    const medals = ['victory'];
    if (game.damageTaken === 0) medals.push('unscathed');
    if (game.mission === 'escort' && game.convoy === 3) medals.push('protector');
    if (game.bossesSunk > 0) medals.push('hunter');
    if (game.mission === 'volcanic' && game.salvageCollected >= campaign.goals.volcanic) medals.push('collector');
    for (const medal of medals) {
      const id = `${campaign.id}/${medal}`;
      if (!progress.service.medals.includes(id)) {
        progress.service.medals.push(id);
        newMedals.push(MEDALS[medal]);
      }
    }
  }
  const earned = [];
  if (success) earned.push('first_victory');
  if (game.bossesSunk > 0) earned.push('boss_hunter');
  if (missionIds.every(id => progress.completedMissions.includes(id))) earned.push('campaign_complete');
  if (game.score >= 1000) earned.push('high_scorer');
  for (const id of earned) if (!progress.achievements.includes(id)) progress.achievements.push(id);
  progress.highScores.push({ score: game.score, mission: `${currentEra().id}/${game.mission}`, when: new Date().toISOString() });
  persistProgress();
  renderCampaign();
  audio.setPaused(true);
  keys.clear();
  ui['game-status'].textContent = success ? 'MISSION COMPLETE' : 'MISSION FAILED';
  ui['overlay-title'].innerHTML = success ? 'MISSION COMPLETE.<br><em>WELL DONE.</em>' : 'PATROL ENDED.<br><em>SAIL AGAIN.</em>';
  const rank = serviceRank(missionIds.filter(id => progress.service.missions.includes(`${campaign.id}/${id}`)).length);
  const promotion = rank !== previousRank ? ` Promoted to ${rank}.` : '';
  const awards = newMedals.length ? ` Medals: ${newMedals.join(', ')}.` : '';
  const handoff = nextCampaign && !nextWasUnlocked && campaignUnlocked(progress.service, game.campaign + 1)
    ? ` ${nextCampaign.name} campaign unlocked: ${nextCampaign.commander} inherits the family log.` : '';
  ui['overlay-copy'].textContent = `${reason} You defeated ${game.kills} hostiles and scored ${game.score} points. Best: ${progress.bestScore}.${promotion}${awards}${handoff}`;
  ui.start.innerHTML = 'RESTART PATROL <span>↗</span>';
  ui.overlay.hidden = false;
  ui.start.focus();
  updateHud();
}

function sonar() {
  if (state !== 'playing' || game.sonarCooldown > 0) return;
  game.sonarTimer = 7;
  game.sonarCooldown = 9 - upgradeLevel('sonar') * 1.5;
  game.rings.push({ x: game.player.x + game.player.w / 2, y: game.player.y + game.player.h / 2, radius: 5, life: 1.4, maxLife: 1.4, color: '#91e4dd' });
  audio.ping();
  updateHud();
}

function deployDecoy() {
  if (state !== 'playing' || game.decoyCount <= 0) return;
  game.decoyCount--;
  game.decoys.push({ x: game.player.x + game.player.w / 2, y: game.player.y + game.player.h / 2, w: 14, h: 14, life: 6 });
  audio.ping();
  updateHud();
}

function useAbility() {
  if (state !== 'playing' || game.abilityCooldown > 0) return;
  const era = currentEra().id;
  const pulse = Boolean(currentStage().ability);
  game.abilityTimer = pulse ? 1.2 : era === 'ww2' ? 6 : era === 'coldwar' ? 4 : 8;
  game.abilityCooldown = pulse ? 24 : era === 'ww2' ? 18 : era === 'coldwar' ? 16 : 22;
  if (pulse) {
    game.pulses.push({ x: game.player.x + game.player.w / 2, y: game.player.y + game.player.h / 2, radius: 0, life: 1.2, hit: new Set() });
    options.vibrate(45);
  } else if (era === 'future') {
    game.drone = { x: game.player.x + game.player.w / 2, y: game.player.y + game.player.h / 2, w: 14, h: 14 };
  }
  audio.ping();
  updateHud();
}

function togglePause() {
  if (state === 'playing') {
    state = 'paused';
    audio.setPaused(true);
    keys.clear();
    ui['game-status'].textContent = 'PATROL PAUSED';
    ui.notice.textContent = 'PAUSED · PRESS P TO RESUME';
  } else if (state === 'paused') {
    state = 'playing';
    audio.setPaused(false);
    lastTime = 0;
    ui['game-status'].textContent = 'PATROL IN PROGRESS';
    ui.notice.textContent = game.noticeTimer > 0 ? 'HULL REPAIRED' : '';
  }
  updateHud();
}

function burst(x, y, color, count = 12) {
  if (count >= 18) options.vibrate(35);
  game.rings.push({ x, y, radius: 5, life: 0.55, maxLife: 0.55, color });
  if (count >= 18 && !options.reducedEffects) {
    game.rings.push({ x, y, radius: 2, life: 0.32, maxLife: 0.32, color: '#fff0c4', delay: 0.035 });
    game.shake = Math.max(game.shake, 0.2);
    game.flash = Math.max(game.flash, 0.12);
  }
  if (game.rings.length > 24) game.rings.shift();
  for (let i = 0; i < (options.reducedEffects ? Math.min(count, 5) : count); i++) {
    const angle = Math.random() * Math.PI * 2, speed = 25 + Math.random() * 100;
    const sparkColor = count >= 18 ? ['#efbc7c', '#fff0c4', '#d97953'][i % 3] : color;
    game.particles.push({ x, y, vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed, life: 0.4 + Math.random() * 0.6, size: 1.5 + Math.random() * 2.5, color: sparkColor });
  }
  if (count >= 18 && !options.reducedEffects) {
    for (let i = 0; i < 7; i++) {
      game.particles.push({ x, y, vx: (Math.random() - 0.5) * 33, vy: -12 - Math.random() * 38, life: 0.7 + Math.random() * 0.6, size: 4 + Math.random() * 5, color: '#b8a58a' });
    }
  }
  if (game.particles.length > 220) game.particles.splice(0, game.particles.length - 220);
}

function hitPlayer(damage) {
  const p = game.player;
  if (p.invulnerable > 0) return;
  const amount = Math.max(1, damage - upgradeLevel('hull') * 3);
  game.damageTaken += amount;
  p.health = Math.max(0, p.health - amount);
  p.invulnerable = 1.2;
  options.vibrate([50, 30, 50]);
  audio.damage();
  burst(p.x + p.w / 2, p.y + p.h / 2, '#f4b77a');
  if (p.health === 0) end();
}

function damageEnemy(enemy, damage, x, y) {
  enemy.health -= damage;
  if (enemy.health > 0) {
    burst(x, y, '#efbc7c', 6);
    return;
  }
  enemy.dead = true;
  burst(enemy.x + enemy.w / 2, enemy.y + enemy.h / 2, '#efbc7c', 18);
  audio.explosion();
  game.kills++;
  game.score += enemy.behavior === 'boss' ? 500 : 100;
  if (enemy.behavior === 'boss') game.bossesSunk++;
  const unlocked = ERAS.indexOf(eraForKills(game.kills));
  if (unlocked > progress.unlockedEra) {
    progress.unlockedEra = unlocked;
    persistProgress();
  }
  if (ERAS.some(era => era.kills > 0 && era.kills === game.kills)) {
    game.player.health = Math.min(100, game.player.health + 30);
    game.noticeTimer = 3;
    ui.notice.textContent = 'PATROL MILESTONE · HULL REPAIRED';
    audio.unlock();
  }
}

function pulseReaches(pulse, target) {
  const dx = pulse.x - clamp(pulse.x, target.x, target.x + target.w);
  const dy = pulse.y - clamp(pulse.y, target.y, target.y + target.h);
  return dx * dx + dy * dy <= pulse.radius * pulse.radius;
}

function update(dt) {
  const p = game.player, era = currentEra(), stage = currentStage();
  const tier = missionIds.indexOf(game.mission);
  game.elapsed += dt;
  game.sonarTimer = Math.max(0, game.sonarTimer - dt);
  game.sonarCooldown = Math.max(0, game.sonarCooldown - dt);
  game.abilityTimer = Math.max(0, game.abilityTimer - dt);
  game.abilityCooldown = Math.max(0, game.abilityCooldown - dt);
  if (!game.abilityTimer) game.drone = null;
  const dx = (keys.has('ArrowRight') || keys.has('KeyD') ? 1 : 0) - (keys.has('ArrowLeft') || keys.has('KeyA') ? 1 : 0);
  const dy = (keys.has('ArrowDown') || keys.has('KeyS') ? 1 : 0) - (keys.has('ArrowUp') || keys.has('KeyW') ? 1 : 0);
  const norm = dx && dy ? Math.SQRT1_2 : 1;
  const speed = stage.speed * (game.abilityTimer > 0 && era.id === 'ww2' ? 0.5 : game.abilityTimer > 0 && era.id === 'coldwar' ? 1.7 : 1);
  const moving = game.drone || p;
  moving.x = clamp(moving.x + dx * speed * norm * dt, 15, W - moving.w - 15);
  moving.y = clamp(moving.y + dy * speed * norm * dt, surface + 32, H - moving.h - 30);
  p.invulnerable = Math.max(0, p.invulnerable - dt);
  game.fireTimer -= dt;
  if (keys.has('Space') && game.fireTimer <= 0 && game.torpedoes.length < 24) {
    const type = torpedoTypes[ui['torpedo-select']?.value] || torpedoTypes.standard;
    game.torpedoes.push({ x: p.x + p.w - 5, y: p.y + 16, w: 24, h: 5, trailTimer: 0, speed: type.speed, damage: type.damage + upgradeLevel('torpedo') });
    audio.shot();
    game.fireTimer = stage.reload * type.reload;
  }
  game.enemyTimer -= dt;
  if (game.enemyTimer <= 0 && game.enemies.length < 12) {
    const behaviors = game.mission === 'volcanic' ? ['patrol', 'weave', 'hunter', 'diver'] : ['patrol', 'weave', 'hunter'];
    if (tier >= 1) behaviors.push('hunter');
    if (tier >= 2 && game.mission !== 'volcanic') behaviors.push('diver');
    if (era.id === 'future') behaviors.push('drone', 'drone');
    const behavior = behaviors[Math.floor(Math.random() * behaviors.length)];
    game.enemies.push({ x: W + 30, y: surface + 45 + Math.random() * (H - surface - 115), w: behavior === 'drone' ? 50 : 90, h: behavior === 'drone' ? 20 : 28, speed: (behavior === 'drone' ? 130 : 75) + tier * 8 + Math.random() * 45 + Math.min(game.kills * 2, 45), health: (behavior === 'hunter' ? 2 : 1) + Math.floor(tier / 2), vessel: behavior === 'drone' ? 'AUTONOMOUS DRONE' : stage.enemy.name, behavior, phase: Math.random() * 6 });
    game.enemyTimer = Math.max(1.05, 2.4 - game.kills * 0.035) + Math.random() * 0.7;
  }
  game.bossTimer -= dt;
  if (game.bossTimer <= 0 && game.enemies.length < 12) {
    const health = (game.mission === 'volcanic' ? 9 : 6) + Math.floor(tier / 2);
    game.enemies.push({ x: W + 30, y: surface + 120, w: 150, h: 44, speed: 55 + tier * 5, health, maxHealth: health, vessel: (stage.boss || stage.enemy).name, behavior: 'boss', pattern: game.mission === 'volcanic' ? 'volcanic' : 'standard', phase: 0, attackTimer: 2, attackInterval: 2.5 - tier * 0.15 });
    game.bossTimer = 25;
  }
  const shipX = W * 0.68 + Math.sin(clock * 0.2) * 90;
  const lightX = shipX + 50 + Math.sin(clock * 0.7) * 220;
  const illuminated = Math.abs((p.x + p.w / 2) - lightX) < 70 && p.y < surface + 230;
  game.chargeTimer -= dt;
  if (game.chargeTimer <= 0 && game.charges.length < 20 && !(era.id === 'ww2' && game.abilityTimer > 0)) {
    game.charges.push({ x: clamp(p.x + 50 + (Math.random() - 0.2) * 200, 30, W - 30), y: surface, w: 18, h: 18, speed: 95 + Math.min(game.kills * 2, 50) });
    audio.ping();
    game.chargeTimer = (illuminated ? 0.6 : 1) * (Math.max(1.8, 3.8 - game.kills * 0.05) + Math.random());
  }
  for (const t of game.torpedoes) {
    t.x += t.speed * dt;
    t.trailTimer -= dt;
    if (t.trailTimer <= 0 && !options.reducedEffects) {
      game.particles.push({ x: t.x, y: t.y + 2, vx: -34, vy: (Math.random() - 0.5) * 10, life: 0.26, size: 2, color: '#b8d5c6' });
      t.trailTimer = 0.035;
    }
  }
  for (const e of game.enemies) {
    e.x -= e.speed * dt;
    e.phase += dt;
    if (e.behavior === 'weave' || e.behavior === 'boss') e.y += Math.sin(e.phase * 2) * 65 * dt;
    if (e.behavior === 'hunter') e.y += Math.sign(p.y - e.y) * 45 * dt;
    if (e.behavior === 'diver') e.y += Math.sin(e.phase * 3) * 120 * dt;
    if (e.behavior === 'drone') e.y += Math.sign(p.y - e.y) * 65 * dt;
    e.y = clamp(e.y, surface + 30, H - e.h - 30);
    if (e.behavior === 'boss') {
      e.attackTimer -= dt;
      if (e.attackTimer <= 0 && game.charges.length < 20) {
        game.charges.push({ x: e.x, y: e.y + e.h, w: 18, h: 18, speed: 120 });
        if (e.pattern === 'volcanic' && game.charges.length < 20) game.charges.push({ x: e.x + 55, y: e.y + e.h, w: 18, h: 18, speed: 165 });
        e.attackTimer = e.attackInterval ?? 2.5;
      }
    }
    if (game.mission === 'escort' && !e.passed && e.x + e.w < 0) {
      e.passed = true;
      game.convoy--;
    }
  }
  for (const c of game.charges) {
    const decoy = game.drone || game.decoys[game.decoys.length - 1];
    if (decoy) c.x += clamp(decoy.x - c.x, -150 * dt, 150 * dt);
    c.y += c.speed * dt;
    if (decoy && overlaps(c, decoy)) {
      c.dead = true;
      burst(c.x, c.y, '#eab985');
      if (decoy === game.drone) {
        game.drone = null;
        game.abilityTimer = 0;
      }
    }
  }
  for (const d of game.decoys) d.life -= dt;
  for (const item of game.salvage) {
    if (!item.dead && overlaps(p, item)) {
      item.dead = true;
      game.salvageCollected++;
      game.score += 150;
      burst(item.x, item.y, '#e8d596');
      audio.ping();
    }
  }
  game.salvage = game.salvage.filter(item => !item.dead);
  for (const particle of game.particles) {
    particle.x += particle.vx * dt;
    particle.y += particle.vy * dt;
    particle.vy += 24 * dt;
    particle.vx *= 1 - Math.min(dt * 0.8, 0.08);
    particle.life -= dt;
  }
  for (const ring of game.rings) {
    if (ring.delay > 0) { ring.delay -= dt; continue; }
    ring.radius += 165 * dt;
    ring.life -= dt;
  }
  game.shake = Math.max(0, game.shake - dt);
  game.flash = Math.max(0, game.flash - dt);
  for (const pulse of game.pulses) {
    pulse.radius += 240 * Math.min(dt, pulse.life);
    pulse.life -= dt;
    for (const charge of game.charges) {
      if (!charge.dead && pulseReaches(pulse, charge)) {
        charge.dead = true;
        burst(charge.x, charge.y, '#91e4dd');
      }
    }
    for (const enemy of game.enemies) {
      if (!enemy.dead && !pulse.hit.has(enemy) && pulseReaches(pulse, enemy)) {
        pulse.hit.add(enemy);
        damageEnemy(enemy, 3, enemy.x, enemy.y);
      }
    }
  }
  game.pulses = game.pulses.filter(pulse => pulse.life > 0);
  for (const t of game.torpedoes) {
    for (const m of game.mines) {
      if (!t.dead && !m.dead && (game.sonarTimer > 0 || (era.id === 'modern' && game.abilityTimer > 0)) && overlaps(t, m)) {
        t.dead = m.dead = true;
        game.minesCleared++;
        game.score += 75;
        burst(m.x + 13, m.y + 13, '#efbc7c', 18);
        audio.explosion();
      }
    }
    for (const e of game.enemies) {
      if (!t.dead && !e.dead && overlaps(t, e)) {
        t.dead = true;
        damageEnemy(e, t.damage, t.x, t.y);
      }
    }
  }
  for (const e of game.enemies) {
    if (!e.dead && overlaps(p, e)) {
      e.dead = true;
      burst(e.x + e.w / 2, e.y + e.h / 2, '#efbc7c', 18);
      audio.explosion();
      hitPlayer(25);
      if (state !== 'playing') return;
    }
  }
  for (const c of game.charges) {
    if (!c.dead && overlaps(p, c)) {
      c.dead = true;
      burst(c.x, c.y, '#eab985', 22);
      audio.explosion();
      hitPlayer(20);
      if (state !== 'playing') return;
    }
  }
  let replacementMines = 0;
  for (const m of game.mines) {
    if (!m.dead && overlaps(p, m)) {
      m.dead = true;
      hitPlayer(30);
      burst(m.x + 13, m.y + 13, '#efbc7c', 18);
      audio.explosion();
      if (state !== 'playing') return;
      replacementMines++;
    }
  }
  for (let i = 0; i < replacementMines; i++) game.mines.push({ x: W - 55, y: 120 + Math.random() * (H - 190), w: 26, h: 26 });
  game.torpedoes = game.torpedoes.filter(t => !t.dead && t.x < W + 30);
  game.enemies = game.enemies.filter(e => !e.dead && e.x + e.w > -30);
  game.charges = game.charges.filter(c => !c.dead && c.y < H - 10);
  game.mines = game.mines.filter(m => !m.dead);
  game.decoys = game.decoys.filter(d => d.life > 0);
  game.particles = game.particles.filter(particle => particle.life > 0);
  game.rings = game.rings.filter(ring => ring.life > 0);
  if (game.noticeTimer > 0) {
    game.noticeTimer -= dt;
    if (game.noticeTimer <= 0) ui.notice.textContent = '';
  }
  if (state === 'playing') {
    if (game.mission === 'escort' && game.convoy <= 0) end(false, 'The convoy was lost.');
    else if (game.mission === 'escort' && game.elapsed >= era.goals.escort) end(true, 'The convoy reached safe waters.');
    else if (game.mission === 'minefield' && game.minesCleared >= era.goals.minefield) end(true, 'The minefield is clear.');
    else if (game.mission === 'deep' && game.kills >= era.goals.deep && game.bossesSunk >= 1) end(true, 'The deep-ocean threat has been eliminated.');
    else if (game.mission === 'volcanic' && game.salvageCollected >= era.goals.volcanic) end(true, 'The research capsules are safe.');
  }
  updateHud();
}

function submarine(x, y, w, h, friendly, variant = 0) {
  ctx.save();
  ctx.translate(x, y);
  if (!friendly) { ctx.translate(w, 0); ctx.scale(-1, 1); }
  ctx.fillStyle = friendly ? '#a9bca6' : '#587b78';
  ctx.beginPath();
  ctx.moveTo(0, h * 0.48); ctx.lineTo(12, h * 0.22); ctx.lineTo(w * 0.78, h * 0.22);
  ctx.quadraticCurveTo(w, h * 0.25, w, h * 0.5);
  ctx.quadraticCurveTo(w * 0.92, h * 0.87, w * 0.73, h * 0.87);
  ctx.lineTo(15, h * 0.87); ctx.closePath(); ctx.fill();
  ctx.fillStyle = friendly ? '#c5d0b6' : '#74918b';
  ctx.beginPath(); ctx.moveTo(w * 0.34, h * 0.25); ctx.lineTo(w * 0.4, -h * 0.15); ctx.lineTo(w * (variant ? 0.55 : 0.51), -h * 0.15); ctx.lineTo(w * 0.58, h * 0.25); ctx.fill();
  ctx.fillRect(w * 0.45, -h * 0.35, 3, h * 0.25);
  ctx.fillStyle = friendly ? '#607d73' : '#365c5b';
  ctx.fillRect(w * 0.2, h * 0.43, w * 0.47, 2);
  ctx.fillRect(3, h * 0.05, 5, h * 0.75);
  if (friendly) { ctx.fillStyle = '#d6ed83'; ctx.fillRect(w * 0.64, h * 0.39, 5, 3); }
  ctx.restore();
}

function drawRidge(base, amplitude, wavelength, speed, color, phase) {
  ctx.beginPath();
  ctx.moveTo(0, H);
  for (let x = 0; x <= W; x += 16) {
    const y = base + Math.sin((x + clock * speed + phase) / wavelength) * amplitude
      + Math.sin((x - clock * speed * 0.43 + phase) / (wavelength * 0.48)) * amplitude * 0.28;
    ctx.lineTo(x, y);
  }
  ctx.lineTo(W, H);
  ctx.closePath();
  ctx.fillStyle = color;
  ctx.fill();
}

function draw() {
  const gradient = ctx.createLinearGradient(0, 0, 0, H);
  const colors = missions[game?.mission || 'escort'].colors;
  [0, 0.09, 0.38, 0.72, 1].forEach((stop, i) => gradient.addColorStop(stop, colors[i]));
  ctx.fillStyle = gradient; ctx.fillRect(0, 0, W, H);
  ctx.save();
  if (game?.shake > 0 && !options.reducedEffects) {
    const strength = game.shake * 24;
    ctx.translate((Math.random() - 0.5) * strength, (Math.random() - 0.5) * strength);
  }
  // Sunbeams break into wavering shafts as they descend through the water.
  for (let i = 0; i < (options.reducedEffects ? 2 : 8); i++) {
    const x = ((i * 157 - clock * (5 + i % 3 * 2)) % (W + 150) + W + 150) % (W + 150) - 75;
    const width = 23 + i % 3 * 12;
    const beam = ctx.createLinearGradient(0, surface, 0, H * 0.8);
    beam.addColorStop(0, 'rgba(202,226,184,0.13)');
    beam.addColorStop(0.55, 'rgba(138,200,179,0.045)');
    beam.addColorStop(1, 'rgba(87,162,157,0)');
    ctx.fillStyle = beam;
    ctx.beginPath();
    ctx.moveTo(x, surface); ctx.lineTo(x + width, surface);
    ctx.lineTo(x - 115 + Math.sin(clock * 0.17 + i) * 26, H * 0.84);
    ctx.lineTo(x - 156 + Math.sin(clock * 0.17 + i) * 26, H * 0.84);
    ctx.closePath(); ctx.fill();
  }
  // Shallow caustics dance immediately below the surface.
  ctx.lineWidth = 1.2;
  for (let band = 0; band < 7; band++) {
    ctx.beginPath();
    for (let x = 0; x <= W; x += 12) {
      const y = surface + 9 + band * 10 + Math.sin(x / (27 + band * 2) + clock * (0.8 + band * 0.05) + band) * (2 + band * 0.25);
      if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    }
    ctx.strokeStyle = `rgba(183,220,190,${0.1 - band * 0.008})`;
    ctx.stroke();
  }
  // Three independently drifting ridgelines create distant-to-near parallax.
  drawRidge(H - 128, 21, 108, 4, '#244a4a', 20);
  drawRidge(H - 79, 28, 126, 12, '#1b3f40', 140);
  drawRidge(H - 35, 22, 82, 24, '#102f34', 330);
  // Suspended silt and tiny bubbles give the water depth and scale.
  for (let i = 0; i < (options.reducedEffects ? 12 : 54); i++) {
    const x = (i * 197 + clock * (3 + i % 5 * 1.4)) % W;
    const y = surface + 32 + (i * 83 % (H - surface - 55));
    const radius = i % 9 === 0 ? 1.7 : 0.8;
    const shimmer = 0.13 + (Math.sin(clock * 1.7 + i * 4) + 1) * 0.07;
    ctx.fillStyle = `rgba(194,222,198,${shimmer})`;
    ctx.beginPath(); ctx.arc(x, y + Math.sin(clock + i) * 2, radius, 0, Math.PI * 2); ctx.fill();
  }
  for (let i = 0; i < (options.reducedEffects ? 2 : 8); i++) {
    const x = (i * 143 + clock * (9 + i % 3 * 4)) % W;
    const y = H - 32 - ((clock * (15 + i % 4 * 3) + i * 71) % (H - surface - 55));
    ctx.strokeStyle = 'rgba(185,222,205,0.28)';
    ctx.lineWidth = 1;
    ctx.beginPath(); ctx.arc(x, y, 2 + (i % 3), 0, Math.PI * 1.45); ctx.stroke();
  }
  const haze = ctx.createLinearGradient(0, surface, 0, H);
  haze.addColorStop(0, 'rgba(129,177,157,0.035)');
  haze.addColorStop(0.55, 'rgba(10,33,40,0)');
  haze.addColorStop(1, 'rgba(2,14,22,0.38)');
  ctx.fillStyle = haze; ctx.fillRect(0, surface, W, H - surface);
  ctx.fillStyle = '#91b5a0'; ctx.fillRect(0, surface - 2, W, 2);
  ctx.fillStyle = 'rgba(218,231,198,0.54)';
  ctx.beginPath(); ctx.moveTo(0, surface - 3);
  for (let x = 0; x <= W; x += 12) ctx.lineTo(x, surface - 3 + Math.sin(x / 24 + clock * 1.1) * 1.1);
  ctx.lineTo(W, surface + 1); ctx.lineTo(0, surface + 1); ctx.fill();
  // Surface patrol ship marks the source of falling depth charges.
  const shipX = (W * 0.68 + Math.sin(clock * 0.2) * 90);
  const lightX = shipX + 50 + Math.sin(clock * 0.7) * 220;
  ctx.fillStyle = 'rgba(242, 235, 174, 0.10)';
  ctx.beginPath(); ctx.moveTo(shipX + 50, surface); ctx.lineTo(lightX - 70, surface + 230); ctx.lineTo(lightX + 70, surface + 230); ctx.closePath(); ctx.fill();
  ctx.fillStyle = '#243c3b'; ctx.beginPath(); ctx.moveTo(shipX, surface - 12); ctx.lineTo(shipX + 100, surface - 12); ctx.lineTo(shipX + 88, surface - 3); ctx.lineTo(shipX + 14, surface - 3); ctx.fill();
  ctx.fillRect(shipX + 38, surface - 23, 28, 11); ctx.fillRect(shipX + 51, surface - 31, 3, 10);
  if (!game) return;
  if (game.mission === 'escort') {
    ctx.fillStyle = '#bcc9b1';
    ctx.fillRect(90, surface - 10, 105, 8);
    ctx.fillRect(125, surface - 20, 33, 10);
  }
  for (const e of game.enemies) {
    ctx.globalAlpha = e.behavior === 'hunter' && game.campaign === 2 && game.sonarTimer <= 0 && game.abilityTimer <= 0 ? 0.3 : 1;
    if (e.behavior === 'drone') {
      ctx.fillStyle = '#bf8f75'; ctx.fillRect(e.x, e.y + 5, e.w, e.h - 10);
      ctx.strokeStyle = '#e2c29c'; ctx.strokeRect(e.x + 8, e.y, e.w - 16, e.h);
    } else submarine(e.x, e.y, e.w, e.h, false, e.behavior === 'boss');
    ctx.globalAlpha = 1;
    if (e.behavior === 'hunter' && game.campaign === 2 && game.abilityTimer > 0) {
      ctx.strokeStyle = '#d4ed73'; ctx.strokeRect(e.x - 4, e.y - 7, e.w + 8, e.h + 14);
    }
    if (e.behavior === 'boss') {
      ctx.fillStyle = '#dca578'; ctx.fillRect(e.x, e.y - 14, e.w * e.health / (e.maxHealth ?? (e.pattern === 'volcanic' ? 9 : 6)), 3);
      ctx.font = '10px monospace'; ctx.fillText(e.vessel || 'FLAGSHIP', e.x, e.y - 19);
    }
  }
  if (game.sonarTimer > 0 || (game.campaign === 2 && game.abilityTimer > 0)) for (const m of game.mines) {
    ctx.strokeStyle = '#f2be86'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(m.x + 13, m.y + 13, 12, 0, Math.PI * 2); ctx.stroke();
    ctx.beginPath(); ctx.moveTo(m.x, m.y + 13); ctx.lineTo(m.x + 26, m.y + 13); ctx.moveTo(m.x + 13, m.y); ctx.lineTo(m.x + 13, m.y + 26); ctx.stroke();
  }
  for (const item of game.salvage) {
    ctx.fillStyle = '#e8d596'; ctx.fillRect(item.x, item.y, item.w, item.h);
    ctx.strokeStyle = '#6f5344'; ctx.strokeRect(item.x + 4, item.y + 4, item.w - 8, item.h - 8);
  }
  for (const d of game.decoys) {
    ctx.strokeStyle = '#b1e6d5'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(d.x + 7, d.y + 7, 7 + Math.sin(clock * 7) * 3, 0, Math.PI * 2); ctx.stroke();
  }
  if (game.drone) {
    ctx.strokeStyle = '#d4ed73'; ctx.lineWidth = 3;
    ctx.strokeRect(game.drone.x, game.drone.y, game.drone.w, game.drone.h);
  }
  for (const pulse of game.pulses) {
    ctx.strokeStyle = '#91e4ff'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(pulse.x, pulse.y, pulse.radius, 0, Math.PI * 2); ctx.stroke();
  }
  for (const t of game.torpedoes) {
    ctx.fillStyle = 'rgba(165,211,194,0.42)';
    ctx.beginPath(); ctx.ellipse(t.x - 12, t.y + 3, 13, 2 + Math.sin(clock * 12 + t.x) * 0.5, 0, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#e0e8c1'; ctx.fillRect(t.x, t.y, t.w, t.h);
    ctx.shadowColor = '#d4edbc'; ctx.shadowBlur = 9;
    ctx.fillStyle = '#e9f2d2'; ctx.fillRect(t.x + t.w - 4, t.y + 1, 4, 3);
    ctx.shadowBlur = 0;
  }
  for (const c of game.charges) {
    ctx.fillStyle = '#d7a977'; ctx.beginPath(); ctx.arc(c.x + 9, c.y + 9, 8, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = '#714d43'; ctx.beginPath(); ctx.moveTo(c.x + 4, c.y + 9); ctx.lineTo(c.x + 14, c.y + 9); ctx.stroke();
  }
  for (const p of game.particles) {
    ctx.globalAlpha = Math.max(0, p.life);
    ctx.fillStyle = p.color;
    ctx.shadowColor = p.color; ctx.shadowBlur = p.size * 2;
    ctx.beginPath(); ctx.arc(p.x, p.y, p.size * Math.min(1, p.life * 2), 0, Math.PI * 2); ctx.fill();
  }
  ctx.shadowBlur = 0;
  ctx.globalAlpha = 1;
  for (const ring of game.rings) {
    if (ring.delay > 0) continue;
    ctx.globalAlpha = Math.max(0, ring.life / ring.maxLife) * 0.72;
    ctx.strokeStyle = ring.color; ctx.lineWidth = 2.5 * Math.max(0.35, ring.life / ring.maxLife);
    ctx.shadowColor = ring.color; ctx.shadowBlur = 13;
    ctx.beginPath(); ctx.ellipse(ring.x, ring.y, ring.radius, ring.radius * 0.68, 0, 0, Math.PI * 2); ctx.stroke();
  }
  ctx.shadowBlur = 0;
  ctx.globalAlpha = 1;
  if (game.flash > 0 && !options.reducedEffects) {
    ctx.fillStyle = `rgba(255,226,171,${game.flash * 0.48})`;
    ctx.fillRect(0, 0, W, H);
  }
  ctx.globalAlpha = game.player.invulnerable > 0 && Math.floor(game.player.invulnerable * 10) % 2 ? .35 : 1;
  submarine(game.player.x, game.player.y, game.player.w, game.player.h, true, missionIds.indexOf(game.mission) >= 2);
  if (currentStage().ability) {
    ctx.strokeStyle = '#91e4ff'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(game.player.x + 14, game.player.y + 23);
    ctx.lineTo(game.player.x + 72, game.player.y + 23);
    ctx.lineTo(game.player.x + 91, game.player.y + 16); ctx.stroke();
    ctx.fillStyle = '#91e4ff'; ctx.fillRect(game.player.x + 20, game.player.y + 11, 25, 3);
    if (!options.reducedEffects) {
      ctx.fillStyle = 'rgba(145,228,255,0.5)';
      ctx.beginPath(); ctx.ellipse(game.player.x - 7, game.player.y + 17, 12, 4, 0, 0, Math.PI * 2); ctx.fill();
    }
  }
  ctx.globalAlpha = 1;
  ctx.restore();
}

function frame(time) {
  const dt = lastTime ? Math.min((time - lastTime) / 1000, 0.05) : 0;
  lastTime = time;
  if (state !== 'paused') clock += dt;
  if (state === 'playing') update(dt);
  draw();
  requestAnimationFrame(frame);
}

const supported = new Set(['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'KeyW', 'KeyA', 'KeyS', 'KeyD', 'Space', 'KeyP', 'KeyQ', 'KeyE', 'KeyF']);
window.addEventListener('keydown', event => {
  if (ui['archive-dialog']?.open) return;
  if (!supported.has(event.code)) return;
  if (event.target instanceof Element && event.target.closest('input, select, textarea, button, [contenteditable="true"]')) return;
  event.preventDefault();
  if (event.code === 'KeyP' && !event.repeat) togglePause();
  else if (event.code === 'KeyQ' && !event.repeat) sonar();
  else if (event.code === 'KeyE' && !event.repeat) deployDecoy();
  else if (event.code === 'KeyF' && !event.repeat) useAbility();
  else if (state === 'playing') keys.add(event.code);
});
window.addEventListener('keyup', event => keys.delete(event.code));
window.addEventListener('blur', () => { if (state === 'playing') togglePause(); });
ui.start.addEventListener('click', start);
ui.sonar?.addEventListener('click', () => sonar());
ui.decoy?.addEventListener('click', () => deployDecoy());
ui.ability?.addEventListener('click', () => useAbility());
ui['archive-open']?.addEventListener('click', () => {
  renderArchive();
  ui['archive-dialog'].showModal();
});
ui['archive-close']?.addEventListener('click', () => ui['archive-dialog'].close());
ui['torpedo-select']?.addEventListener('change', updateHud);
ui['mission-select']?.addEventListener('change', () => { if (state === 'ready' || state === 'over') { reset(); renderCampaign(); } });
ui['campaign-select']?.addEventListener('change', () => {
  if (state !== 'ready' && state !== 'over') return;
  ui['campaign-select'].value = CAMPAIGNS[selectedCampaignIndex()].id;
  ui['mission-select'].value = missionIds[0];
  reset();
  renderCampaign();
});
document.querySelector('#pause').addEventListener('click', togglePause);
const soundButton = document.querySelector('#sound-toggle');
soundButton.addEventListener('click', () => {
  const enabled = audio.toggle();
  soundButton.textContent = enabled ? 'SOUND ON ♫' : 'SOUND OFF ♫';
  soundButton.setAttribute('aria-pressed', String(enabled));
});
const installButton = document.querySelector('#install');
let installPrompt;
window.addEventListener('beforeinstallprompt', event => {
  event.preventDefault();
  installPrompt = event;
  installButton.hidden = false;
});
installButton.addEventListener('click', async () => {
  if (!installPrompt) return;
  await installPrompt.prompt();
  installPrompt = null;
  installButton.hidden = true;
});
window.addEventListener('appinstalled', () => {
  installPrompt = null;
  installButton.hidden = true;
});
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => navigator.serviceWorker.register('./sw.js').catch(() => {}));
}
// Pointer-activated buttons should not trap gameplay keys; preserve focus for keyboard clicks.
window.addEventListener('click', event => {
  if (event.detail > 0 && event.target instanceof Element) {
    event.target.closest('button')?.blur();
  }
}, true);

document.querySelectorAll('[data-key]').forEach(button => {
  const key = button.dataset.key;
  button.addEventListener('pointerdown', event => {
    event.preventDefault();
    if (state === 'playing') { keys.add(key); button.setPointerCapture(event.pointerId); }
  });
  const release = () => keys.delete(key);
  button.addEventListener('pointerup', release);
  button.addEventListener('pointercancel', release);
  button.addEventListener('lostpointercapture', release);
});
for (const button of ui['upgrade-shop']?.querySelectorAll?.('[data-upgrade]') || []) {
  button.addEventListener('click', () => {
    const id = button.dataset.upgrade;
    if (!upgradeNames.includes(id) || state === 'playing' || state === 'paused') return;
    const level = upgradeLevel(id), cost = (level + 1) * 100;
    if (level >= 3 || progress.credits < cost) return;
    progress.credits -= cost;
    progress.upgrades[id]++;
    persistProgress();
    renderCampaign();
  });
}
reset();
renderCampaign();
requestAnimationFrame(frame);
