const WIDTH = 1280;
const HEIGHT = 540;
const palettes = {
  escort: ['#294853', '#1d3943', '#102830'],
  minefield: ['#384e48', '#263e37', '#142d29'],
  deep: ['#28364d', '#192b40', '#0d1d2c'],
  volcanic: ['#514044', '#392d37', '#211e28']
};
const layers = [
  { base: 333, relief: 57, speed: 3 },
  { base: 419, relief: 38, speed: 9 },
  { base: 510, relief: 20, speed: 19 }
];

function random(seed) {
  const value = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return value - Math.floor(value);
}

function heightAt(x, layer) {
  const angle = x / WIDTH * Math.PI * 2;
  return layer.base + layer.relief * (
    Math.sin(angle * 2 + 0.8) * 0.48 +
    Math.sin(angle * 5 + 2.2) * 0.23 +
    Math.sin(angle * 11 + 0.5) * 0.13 +
    Math.sin(angle * 23 + 1.7) * 0.05
  );
}

function paintWreck(ctx, x, y) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(-0.09);
  const metal = ctx.createLinearGradient(0, -42, 0, 10);
  metal.addColorStop(0, '#665d52');
  metal.addColorStop(0.55, '#3a403d');
  metal.addColorStop(1, '#1b2929');
  ctx.fillStyle = metal;
  ctx.beginPath(); ctx.moveTo(-92, -19); ctx.lineTo(-45, -22);
  ctx.lineTo(-38, -15); ctx.lineTo(-29, -23); ctx.lineTo(69, -25);
  ctx.lineTo(91, -32); ctx.lineTo(78, -4); ctx.lineTo(-68, 3);
  ctx.closePath(); ctx.fill();
  ctx.fillStyle = '#283431';
  ctx.beginPath(); ctx.moveTo(-19, -22); ctx.lineTo(-13, -39);
  ctx.lineTo(12, -38); ctx.lineTo(22, -24); ctx.fill();
  ctx.strokeStyle = 'rgba(177,147,112,0.42)'; ctx.lineWidth = 1.5;
  ctx.beginPath(); ctx.moveTo(-75, -16); ctx.lineTo(-47, -17);
  ctx.moveTo(-24, -16); ctx.lineTo(66, -19);
  ctx.moveTo(6, -38); ctx.lineTo(1, -56); ctx.stroke();
  ctx.fillStyle = 'rgba(182,140,99,0.26)';
  for (let i = 0; i < 13; i++) {
    const px = -66 + i * 10;
    ctx.fillRect(px, -12 + random(i + 100) * 5, 3 + random(i + 200) * 6, 1);
  }
  ctx.restore();
}

function paintLayer(ctx, mission, index) {
  const layer = layers[index];
  const top = ctx.createLinearGradient(0, layer.base - layer.relief, 0, HEIGHT);
  top.addColorStop(0, palettes[mission][index]);
  top.addColorStop(1, index === 2 ? '#0a191e' : palettes[mission][Math.min(index + 1, 2)]);
  ctx.beginPath(); ctx.moveTo(0, HEIGHT);
  for (let x = 0; x <= WIDTH; x += 8) ctx.lineTo(x, heightAt(x, layer));
  ctx.lineTo(WIDTH, HEIGHT); ctx.closePath();
  ctx.fillStyle = top; ctx.fill();
  ctx.save();
  ctx.clip();
  for (let i = 0; i < 80; i++) {
    const x = random(i + index * 257 + 18) * WIDTH;
    const y = heightAt(x, layer) + random(i + 179) * 55;
    const width = 15 + random(i + 293) * 45;
    ctx.fillStyle = i % 2 ? 'rgba(5,16,19,0.10)' : 'rgba(184,198,177,0.045)';
    ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + width * 0.6, y + width * 0.15);
    ctx.lineTo(x + width, y + width * 0.65); ctx.lineTo(x + width * 0.2, y + width * 0.4);
    ctx.closePath(); ctx.fill();
  }
  for (let i = 0; i < 620; i++) {
    const x = random(i + index * 821) * WIDTH;
    const depth = random(i + index * 733 + 70) * 95;
    const y = heightAt(x, layer) + depth;
    const length = 5 + random(i + 23) * (index === 0 ? 35 : 25);
    ctx.strokeStyle = i % 4 === 0
      ? 'rgba(171,190,169,0.075)'
      : 'rgba(5,15,20,0.12)';
    ctx.lineWidth = 0.5 + random(i + 450) * 1.8;
    ctx.beginPath(); ctx.moveTo(x, y);
    ctx.lineTo(x + length, y + length * (0.18 + random(i + 98) * 0.18)); ctx.stroke();
  }
  ctx.restore();
  ctx.strokeStyle = 'rgba(174,199,185,0.12)';
  ctx.lineWidth = index === 0 ? 2 : 1;
  ctx.beginPath();
  for (let x = 0; x <= WIDTH; x += 8) {
    const y = heightAt(x, layer);
    if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
  }
  ctx.stroke();
  if (index === 1 && (mission === 'minefield' || mission === 'volcanic')) {
    paintWreck(ctx, 870, heightAt(870, layer) + 10);
  }
  if (index === 1 && mission === 'volcanic') {
    const x = 440, y = heightAt(x, layer);
    ctx.fillStyle = '#211e25';
    ctx.beginPath(); ctx.moveTo(x - 24, y + 4); ctx.lineTo(x - 9, y - 14);
    ctx.lineTo(x + 8, y - 13); ctx.lineTo(x + 24, y + 5); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = 'rgba(238,151,98,0.65)'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(x - 8, y - 12); ctx.lineTo(x + 7, y - 11); ctx.stroke();
  }
}

export function createSceneryRenderer(createCanvas = () => document.createElement('canvas')) {
  let cachedMission;
  let sprites;
  return {
    draw(ctx, mission, clock, reducedEffects = false) {
      if (!Object.hasOwn(palettes, mission)) throw new Error(`Missing scenery for mission: ${mission}`);
      if (cachedMission !== mission) {
        sprites = layers.map((_, index) => {
          const canvas = createCanvas();
          canvas.width = WIDTH;
          canvas.height = HEIGHT;
          const surface = canvas.getContext('2d');
          if (!surface) throw new Error('Unable to create scenery canvas');
          paintLayer(surface, mission, index);
          return canvas;
        });
        cachedMission = mission;
      }
      for (let i = 0; i < layers.length; i++) {
        const offset = (clock * layers[i].speed % WIDTH + WIDTH) % WIDTH;
        ctx.drawImage(sprites[i], -offset, 0);
        ctx.drawImage(sprites[i], WIDTH - offset, 0);
        if (i < 2) {
          const fog = ctx.createLinearGradient(0, layers[i].base - 70, 0, HEIGHT);
          fog.addColorStop(0, 'rgba(100,155,151,0)');
          fog.addColorStop(0.35, 'rgba(100,155,151,0.07)');
          fog.addColorStop(1, 'rgba(20,54,62,0.03)');
          ctx.fillStyle = fog;
          ctx.fillRect(0, layers[i].base - 70, 960, HEIGHT - layers[i].base + 70);
        }
        if (i === 1 && mission === 'volcanic') {
          const x = (440 - offset + WIDTH) % WIDTH;
          const y = heightAt(440, layers[i]) - 14;
          for (let bubble = 0; bubble < (reducedEffects ? 2 : 7); bubble++) {
            const rise = (clock * (10 + bubble % 3 * 3) + bubble * 18) % 115;
            ctx.fillStyle = `rgba(218,160,119,${0.13 * (1 - rise / 115)})`;
            ctx.beginPath(); ctx.arc(x + Math.sin(rise / 17 + bubble) * 5, y - rise, 2 + rise * 0.035, 0, Math.PI * 2); ctx.fill();
          }
        }
      }
    }
  };
}
