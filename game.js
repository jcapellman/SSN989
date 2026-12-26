import { clamp, eraForKills, overlaps } from './core.js';
import { createSoundSystem } from './sound.js';

const canvas = document.querySelector('#game');
const ctx = canvas.getContext('2d');
const ui = Object.fromEntries(['vessel', 'hull', 'health', 'kills', 'score', 'depth', 'overlay', 'overlay-title', 'overlay-copy', 'start', 'game-status', 'era-status', 'notice'].map(id => [id, document.getElementById(id)]));
const W = canvas.width, H = canvas.height, surface = 75;
const keys = new Set();
let state = 'ready', lastTime = 0, clock = 0, game;
const audio = createSoundSystem();

function reset() {
  game = {
    player: { x: 155, y: 285, w: 105, h: 32, health: 100, invulnerable: 0 },
    enemies: [], torpedoes: [], charges: [], particles: [], rings: [],
    kills: 0, score: 0, fireTimer: 0, enemyTimer: 1.5, chargeTimer: 4, noticeTimer: 0, shake: 0, flash: 0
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
  audio.start().catch(() => {});
  audio.setPaused(false);
  keys.clear();
  state = 'playing';
  ui.overlay.hidden = true;
  ui['game-status'].textContent = 'PATROL IN PROGRESS';
  ui.notice.textContent = '';
  lastTime = 0;
}

function end() {
  state = 'over';
  audio.setPaused(true);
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
    audio.setPaused(true);
    keys.clear();
    ui['game-status'].textContent = 'PATROL PAUSED';
    ui.notice.textContent = 'PAUSED · PRESS P TO RESUME';
  } else if (state === 'paused') {
    state = 'playing';
    audio.setPaused(false);
    lastTime = 0;
    ui['game-status'].textContent = 'PATROL IN PROGRESS';
    ui.notice.textContent = game.noticeTimer > 0 ? `${eraForKills(game.kills).name} UNLOCKED` : '';
  }
}

function burst(x, y, color, count = 12) {
  game.rings.push({ x, y, radius: 5, life: 0.55, maxLife: 0.55, color });
  if (count >= 18) {
    game.rings.push({ x, y, radius: 2, life: 0.32, maxLife: 0.32, color: '#fff0c4', delay: 0.035 });
    game.shake = Math.max(game.shake, 0.2);
    game.flash = Math.max(game.flash, 0.12);
  }
  if (game.rings.length > 24) game.rings.shift();
  for (let i = 0; i < count; i++) {
    const angle = Math.random() * Math.PI * 2, speed = 25 + Math.random() * 100;
    const sparkColor = count >= 18 ? ['#efbc7c', '#fff0c4', '#d97953'][i % 3] : color;
    game.particles.push({ x, y, vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed, life: 0.4 + Math.random() * 0.6, size: 1.5 + Math.random() * 2.5, color: sparkColor });
  }
  if (count >= 18) {
    for (let i = 0; i < 7; i++) {
      game.particles.push({ x, y, vx: (Math.random() - 0.5) * 33, vy: -12 - Math.random() * 38, life: 0.7 + Math.random() * 0.6, size: 4 + Math.random() * 5, color: '#b8a58a' });
    }
  }
  if (game.particles.length > 220) game.particles.splice(0, game.particles.length - 220);
}

function hitPlayer(damage) {
  const p = game.player;
  if (p.invulnerable > 0) return;
  p.health = Math.max(0, p.health - damage);
  p.invulnerable = 1.2;
  audio.damage();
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
    game.torpedoes.push({ x: p.x + p.w - 5, y: p.y + 16, w: 24, h: 5, trailTimer: 0 });
    audio.shot();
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
    audio.ping();
    game.chargeTimer = Math.max(1.8, 3.8 - game.kills * 0.05) + Math.random();
  }
  for (const t of game.torpedoes) {
    t.x += 430 * dt;
    t.trailTimer -= dt;
    if (t.trailTimer <= 0) {
      game.particles.push({ x: t.x, y: t.y + 2, vx: -34, vy: (Math.random() - 0.5) * 10, life: 0.26, size: 2, color: '#b8d5c6' });
      t.trailTimer = 0.035;
    }
  }
  for (const e of game.enemies) e.x -= e.speed * dt;
  for (const c of game.charges) c.y += c.speed * dt;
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
  for (const t of game.torpedoes) {
    for (const e of game.enemies) {
      if (!t.dead && !e.dead && overlaps(t, e)) {
        t.dead = e.dead = true;
        burst(e.x + e.w / 2, e.y + e.h / 2, '#efbc7c', 18);
        audio.explosion();
        const previous = eraForKills(game.kills);
        game.kills++;
        game.score += 100;
        const next = eraForKills(game.kills);
        if (next !== previous) {
          p.health = Math.min(100, p.health + 30);
          game.noticeTimer = 3;
          ui.notice.textContent = `${next.name} UNLOCKED · HULL REPAIRED`;
          audio.unlock();
        }
      }
    }
  }
  for (const e of game.enemies) {
    if (!e.dead && overlaps(p, e)) {
      e.dead = true;
      burst(e.x + e.w / 2, e.y + e.h / 2, '#efbc7c', 18);
      audio.explosion();
      hitPlayer(25);
    }
  }
  for (const c of game.charges) {
    if (overlaps(p, c)) {
      c.dead = true;
      burst(c.x, c.y, '#eab985', 22);
      audio.explosion();
      hitPlayer(20);
    }
  }
  game.torpedoes = game.torpedoes.filter(t => !t.dead && t.x < W + 30);
  game.enemies = game.enemies.filter(e => !e.dead && e.x + e.w > -30);
  game.charges = game.charges.filter(c => !c.dead && c.y < H - 10);
  game.particles = game.particles.filter(particle => particle.life > 0);
  game.rings = game.rings.filter(ring => ring.life > 0);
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
  gradient.addColorStop(0, '#739084'); gradient.addColorStop(0.09, '#35656a'); gradient.addColorStop(0.38, '#16444e'); gradient.addColorStop(0.72, '#0d303b'); gradient.addColorStop(1, '#071c27');
  ctx.fillStyle = gradient; ctx.fillRect(0, 0, W, H);
  ctx.save();
  if (game?.shake > 0) {
    const strength = game.shake * 24;
    ctx.translate((Math.random() - 0.5) * strength, (Math.random() - 0.5) * strength);
  }
  // Sunbeams break into wavering shafts as they descend through the water.
  for (let i = 0; i < 8; i++) {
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
  for (let i = 0; i < 54; i++) {
    const x = (i * 197 + clock * (3 + i % 5 * 1.4)) % W;
    const y = surface + 32 + (i * 83 % (H - surface - 55));
    const radius = i % 9 === 0 ? 1.7 : 0.8;
    const shimmer = 0.13 + (Math.sin(clock * 1.7 + i * 4) + 1) * 0.07;
    ctx.fillStyle = `rgba(194,222,198,${shimmer})`;
    ctx.beginPath(); ctx.arc(x, y + Math.sin(clock + i) * 2, radius, 0, Math.PI * 2); ctx.fill();
  }
  for (let i = 0; i < 8; i++) {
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
  ctx.fillStyle = '#243c3b'; ctx.beginPath(); ctx.moveTo(shipX, surface - 12); ctx.lineTo(shipX + 100, surface - 12); ctx.lineTo(shipX + 88, surface - 3); ctx.lineTo(shipX + 14, surface - 3); ctx.fill();
  ctx.fillRect(shipX + 38, surface - 23, 28, 11); ctx.fillRect(shipX + 51, surface - 31, 3, 10);
  if (!game) return;
  for (const e of game.enemies) submarine(e.x, e.y, e.w, e.h, false);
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
  if (game.flash > 0) {
    ctx.fillStyle = `rgba(255,226,171,${game.flash * 0.48})`;
    ctx.fillRect(0, 0, W, H);
  }
  ctx.globalAlpha = game.player.invulnerable > 0 && Math.floor(game.player.invulnerable * 10) % 2 ? .35 : 1;
  submarine(game.player.x, game.player.y, game.player.w, game.player.h, true, game.kills >= 5);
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
