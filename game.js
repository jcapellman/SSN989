import { clamp, eraForKills, overlaps } from './core.js';

const canvas = document.querySelector('#game');
const ctx = canvas.getContext('2d');
const ui = Object.fromEntries(['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay', 'overlay-title', 'overlay-copy', 'start', 'game-status', 'era-status', 'notice'].map(id => [id, document.getElementById(id)]));
const W = canvas.width, H = canvas.height, surface = 75;
const keys = new Set();
let state = 'ready', lastTime = 0, clock = 0, game;

function reset() {
  game = {
    player: { x: 155, y: 285, w: 105, h: 32, health: 100, invulnerable: 0 },
    enemies: [], torpedoes: [], charges: [], particles: [],
    kills: 0, score: 0, fireTimer: 0, enemyTimer: 1.5, chargeTimer: 4, noticeTimer: 0
  };
  updateHud();
}

function updateHud() {
  const era = eraForKills(game.kills);
  ui.vessel.innerHTML = `${era.name} <small> / ${era.year}</small>`;
  ui.hull.style.width = `${game.player.health}%`;
  ui.health.textContent = `${game.player.health}%`;
  ui.kills.textContent = String(game.kills).padStart(2, '0');
  ui.score.textContent = String(game.score).padStart(6, '0');
  ui.depth.textContent = `DEPTH   ${Math.round((game.player.y - surface) * 0.7 + 35)} M`;
  ui['era-status'].textContent = era.label;
}

function start() {
  reset();
  keys.clear();
  state = 'playing';
  ui.overlay.hidden = true;
  ui['game-status'].textContent = 'PATROL IN PROGRESS';
  ui.notice.textContent = '';
  lastTime = 0;
}

function end() {
  state = 'over';
  keys.clear();
  ui['game-status'].textContent = 'PATROL ENDED';
  ui['overlay-title'].innerHTML = 'PATROL ENDED.<br><em>SAIL AGAIN.</em>';
  ui['overlay-copy'].textContent = `Your vessel was lost at sea. You sank ${game.kills} hostile ${game.kills === 1 ? 'submarine' : 'submarines'} and scored ${game.score} points.`;
  ui.start.innerHTML = 'RESTART PATROL <span>↗</span>';
  ui.overlay.hidden = false;
  ui.start.focus();
}

function togglePause() {
  if (state === 'playing') {
    state = 'paused';
    keys.clear();
    ui['game-status'].textContent = 'PATROL PAUSED';
    ui.notice.textContent = 'PAUSED · PRESS P TO RESUME';
  } else if (state === 'paused') {
    state = 'playing';
    lastTime = 0;
    ui['game-status'].textContent = 'PATROL IN PROGRESS';
    ui.notice.textContent = game.noticeTimer > 0 ? `${eraForKills(game.kills).name} UNLOCKED` : '';
  }
}

function burst(x, y, color, count = 12) {
  for (let i = 0; i < count; i++) {
    const angle = Math.random() * Math.PI * 2, speed = 25 + Math.random() * 100;
    game.particles.push({ x, y, vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed, life: 0.4 + Math.random() * 0.6, color });
  }
}

function hitPlayer(damage) {
  const p = game.player;
  if (p.invulnerable > 0) return;
  p.health = Math.max(0, p.health - damage);
  p.invulnerable = 1.2;
  burst(p.x + p.w / 2, p.y + p.h / 2, '#f4b77a');
  if (p.health === 0) end();
}

function update(dt) {
  const p = game.player, era = eraForKills(game.kills);
  const dx = (keys.has('ArrowRight') || keys.has('KeyD') ? 1 : 0) - (keys.has('ArrowLeft') || keys.has('KeyA') ? 1 : 0);
  const dy = (keys.has('ArrowDown') || keys.has('KeyS') ? 1 : 0) - (keys.has('ArrowUp') || keys.has('KeyW') ? 1 : 0);
  const norm = dx && dy ? Math.SQRT1_2 : 1;
  p.x = clamp(p.x + dx * era.speed * norm * dt, 15, W - p.w - 15);
  p.y = clamp(p.y + dy * era.speed * norm * dt, surface + 32, H - p.h - 30);
  p.invulnerable = Math.max(0, p.invulnerable - dt);
  game.fireTimer -= dt;
  if (keys.has('Space') && game.fireTimer <= 0) {
    game.torpedoes.push({ x: p.x + p.w - 5, y: p.y + 16, w: 24, h: 5 });
    game.fireTimer = era.reload;
  }
  game.enemyTimer -= dt;
  if (game.enemyTimer <= 0) {
    game.enemies.push({ x: W + 30, y: surface + 45 + Math.random() * (H - surface - 115), w: 90, h: 28, speed: 75 + Math.random() * 45 + Math.min(game.kills * 2, 45) });
    game.enemyTimer = Math.max(1.05, 2.4 - game.kills * 0.035) + Math.random() * 0.7;
  }
  game.chargeTimer -= dt;
  if (game.chargeTimer <= 0) {
    game.charges.push({ x: clamp(p.x + 50 + (Math.random() - 0.2) * 200, 30, W - 30), y: surface, w: 18, h: 18, speed: 95 + Math.min(game.kills * 2, 50) });
    game.chargeTimer = Math.max(1.8, 3.8 - game.kills * 0.05) + Math.random();
  }
  for (const t of game.torpedoes) t.x += 430 * dt;
  for (const e of game.enemies) e.x -= e.speed * dt;
  for (const c of game.charges) c.y += c.speed * dt;
  for (const particle of game.particles) {
    particle.x += particle.vx * dt;
    particle.y += particle.vy * dt;
    particle.life -= dt;
  }
  for (const t of game.torpedoes) {
    for (const e of game.enemies) {
      if (!t.dead && !e.dead && overlaps(t, e)) {
        t.dead = e.dead = true;
        burst(e.x + e.w / 2, e.y + e.h / 2, '#efbc7c', 18);
        const previous = eraForKills(game.kills);
        game.kills++;
        game.score += 100;
        const next = eraForKills(game.kills);
        if (next !== previous) {
          p.health = Math.min(100, p.health + 30);
          game.noticeTimer = 3;
          ui.notice.textContent = `${next.name} UNLOCKED · HULL REPAIRED`;
        }
      }
    }
  }
  for (const e of game.enemies) {
    if (!e.dead && overlaps(p, e)) {
      e.dead = true;
      burst(e.x + e.w / 2, e.y + e.h / 2, '#efbc7c');
      hitPlayer(25);
    }
  }
  for (const c of game.charges) {
    if (overlaps(p, c)) {
      c.dead = true;
      burst(c.x, c.y, '#eab985');
      hitPlayer(20);
    }
  }
  game.torpedoes = game.torpedoes.filter(t => !t.dead && t.x < W + 30);
  game.enemies = game.enemies.filter(e => !e.dead && e.x + e.w > -30);
  game.charges = game.charges.filter(c => !c.dead && c.y < H - 10);
  game.particles = game.particles.filter(particle => particle.life > 0);
  if (game.noticeTimer > 0) {
    game.noticeTimer -= dt;
    if (game.noticeTimer <= 0) ui.notice.textContent = '';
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

function draw() {
  const gradient = ctx.createLinearGradient(0, 0, 0, H);
  gradient.addColorStop(0, '#42665f'); gradient.addColorStop(0.14, '#28565a'); gradient.addColorStop(0.5, '#133b42'); gradient.addColorStop(1, '#081f29');
  ctx.fillStyle = gradient; ctx.fillRect(0, 0, W, H);
  ctx.fillStyle = '#8ba996'; ctx.fillRect(0, surface - 3, W, 3);
  ctx.fillStyle = '#d0d5b6'; ctx.globalAlpha = 0.12;
  for (let i = 0; i < 7; i++) {
    const x = ((i * 190 - clock * 9) % (W + 200)) - 100;
    ctx.beginPath(); ctx.moveTo(x, surface); ctx.lineTo(x + 40, surface); ctx.lineTo(x - 100, H); ctx.lineTo(x - 180, H); ctx.fill();
  }
  ctx.globalAlpha = 1;
  ctx.strokeStyle = '#b7d0bc'; ctx.globalAlpha = 0.12; ctx.lineWidth = 1;
  for (let i = 0; i < 30; i++) {
    const x = (i * 173 + clock * (i % 3 + 2) * 3) % W, y = surface + 25 + (i * 79 % (H - surface - 40));
    ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 8 + i % 12, y); ctx.stroke();
  }
  ctx.globalAlpha = 1;
  ctx.fillStyle = '#173937'; ctx.beginPath(); ctx.moveTo(0, H - 27);
  for (let x = 0; x <= W; x += 20) ctx.lineTo(x, H - 25 - 8 * Math.sin((x + clock * 10) / 80) - 4 * Math.sin(x / 33));
  ctx.lineTo(W, H); ctx.lineTo(0, H); ctx.fill();
  // Surface patrol ship marks the source of falling depth charges.
  const shipX = (W * 0.68 + Math.sin(clock * 0.2) * 90);
  ctx.fillStyle = '#243c3b'; ctx.beginPath(); ctx.moveTo(shipX, surface - 12); ctx.lineTo(shipX + 100, surface - 12); ctx.lineTo(shipX + 88, surface - 3); ctx.lineTo(shipX + 14, surface - 3); ctx.fill();
  ctx.fillRect(shipX + 38, surface - 23, 28, 11); ctx.fillRect(shipX + 51, surface - 31, 3, 10);
  if (!game) return;
  for (const e of game.enemies) submarine(e.x, e.y, e.w, e.h, false);
  for (const t of game.torpedoes) {
    ctx.fillStyle = '#e0e8c1'; ctx.fillRect(t.x, t.y, t.w, t.h);
    ctx.fillStyle = '#a4d5c0'; ctx.globalAlpha = .5; ctx.fillRect(t.x - 15, t.y + 1, 13, 2); ctx.globalAlpha = 1;
  }
  for (const c of game.charges) {
    ctx.fillStyle = '#d7a977'; ctx.beginPath(); ctx.arc(c.x + 9, c.y + 9, 8, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = '#714d43'; ctx.beginPath(); ctx.moveTo(c.x + 4, c.y + 9); ctx.lineTo(c.x + 14, c.y + 9); ctx.stroke();
  }
  for (const p of game.particles) {
    ctx.globalAlpha = Math.max(0, p.life); ctx.fillStyle = p.color; ctx.fillRect(p.x, p.y, 3, 3);
  }
  ctx.globalAlpha = game.player.invulnerable > 0 && Math.floor(game.player.invulnerable * 10) % 2 ? .35 : 1;
  submarine(game.player.x, game.player.y, game.player.w, game.player.h, true, game.kills >= 5);
  ctx.globalAlpha = 1;
}

function frame(time) {
  const dt = lastTime ? Math.min((time - lastTime) / 1000, 0.05) : 0;
  lastTime = time;
  if (state !== 'paused') clock += dt;
  if (state === 'playing') update(dt);
  draw();
  requestAnimationFrame(frame);
}

const supported = new Set(['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'KeyW', 'KeyA', 'KeyS', 'KeyD', 'Space', 'KeyP']);
window.addEventListener('keydown', event => {
  if (!supported.has(event.code)) return;
  event.preventDefault();
  if (event.code === 'KeyP' && !event.repeat) togglePause();
  else if (state === 'playing') keys.add(event.code);
});
window.addEventListener('keyup', event => keys.delete(event.code));
window.addEventListener('blur', () => { if (state === 'playing') togglePause(); });
ui.start.addEventListener('click', start);
document.querySelector('#pause').addEventListener('click', togglePause);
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
reset();
requestAnimationFrame(frame);
