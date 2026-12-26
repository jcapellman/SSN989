export const VESSEL_PROFILES = {
  'SARGO CLASS':        { family: 'fleet', sailX: 45, sailWidth: 23, sailHeight: 15, gun: 77, deck: 35, vents: 15 },
  'GATO CLASS':         { family: 'fleet', sailX: 46, sailWidth: 22, sailHeight: 13, gun: 76, deck: 34, vents: 14 },
  'BALAO CLASS':        { family: 'fleet', sailX: 47, sailWidth: 19, sailHeight: 12, gun: 77, deck: 34, vents: 12 },
  'TENCH CLASS':        { family: 'fleet', sailX: 47, sailWidth: 18, sailHeight: 12, gun: 76, deck: 34, vents: 11 },
  'TYPE VIIB':          { family: 'uboat', sailX: 48, sailWidth: 17, sailHeight: 15, gun: 77, deck: 35, vents: 10 },
  'TYPE VIIC':          { family: 'uboat', sailX: 48, sailWidth: 18, sailHeight: 15, gun: 76, deck: 35, vents: 12 },
  'TYPE VIIC/41':       { family: 'uboat', sailX: 47, sailWidth: 20, sailHeight: 14, deck: 35, vents: 12, platform: true },
  'TYPE XXI':           { family: 'streamlined', sailX: 47, sailWidth: 20, sailHeight: 13, deck: 35, vents: 7 },
  'S CLASS':            { family: 'fleet', sailX: 48, sailWidth: 20, sailHeight: 15, gun: 77, deck: 35, vents: 9 },
  'WHISKEY CLASS':      { family: 'streamlined', sailX: 45, sailWidth: 20, sailHeight: 15, deck: 35, vents: 8 },
  'NAUTILUS':           { family: 'nuclear', sailX: 43, sailWidth: 17, sailHeight: 15, deck: 35, propeller: true },
  'STURGEON CLASS':     { family: 'nuclear', sailX: 45, sailWidth: 16, sailHeight: 16, deck: 34, sailPlanes: true, propeller: true },
  'LOS ANGELES CLASS':  { family: 'nuclear', sailX: 44, sailWidth: 15, sailHeight: 13, deck: 34, bowPlanes: true, propeller: true },
  'VICTOR I CLASS':     { family: 'nuclear', sailX: 45, sailWidth: 15, sailHeight: 14, deck: 34, bowPlanes: true, propeller: true },
  'VICTOR III CLASS':   { family: 'nuclear', sailX: 45, sailWidth: 15, sailHeight: 13, deck: 34, bowPlanes: true, propeller: true, tailPod: true },
  'SEAWOLF CLASS':      { family: 'nuclear', sailX: 43, sailWidth: 17, sailHeight: 13, deck: 33, bowPlanes: true, pumpjet: true },
  'VIRGINIA CLASS':     { family: 'nuclear', sailX: 43, sailWidth: 16, sailHeight: 13, deck: 34, bowPlanes: true, pumpjet: true },
  'VIRGINIA BLOCK III': { family: 'nuclear', sailX: 43, sailWidth: 16, sailHeight: 12, deck: 34, bowPlanes: true, pumpjet: true, bowPanel: true },
  'VIRGINIA BLOCK IV':  { family: 'nuclear', sailX: 44, sailWidth: 16, sailHeight: 12, deck: 34, bowPlanes: true, pumpjet: true, bowPanel: true, markings: true },
  'AKULA I CLASS':      { family: 'nuclear', sailX: 44, sailWidth: 16, sailHeight: 14, deck: 33, bowPlanes: true, propeller: true, tailPod: true },
  'IMPROVED AKULA':     { family: 'nuclear', sailX: 44, sailWidth: 17, sailHeight: 13, deck: 33, bowPlanes: true, propeller: true, tailPod: true, markings: true },
  'YASEN CLASS':        { family: 'nuclear', sailX: 45, sailWidth: 17, sailHeight: 12, deck: 33, bowPlanes: true, pumpjet: true, tailPod: true },
  'YASEN-M CLASS':      { family: 'nuclear', sailX: 46, sailWidth: 16, sailHeight: 12, deck: 33, bowPlanes: true, pumpjet: true, tailPod: true, markings: true },
  'ORCA FLIGHT I':      { family: 'future', sailX: 43, sailWidth: 16, sailHeight: 12, deck: 33, pumpjet: true },
  'ORCA FLIGHT II':     { family: 'future', sailX: 44, sailWidth: 17, sailHeight: 11, deck: 33, pumpjet: true, bowPanel: true },
  'ORCA FLIGHT III':    { family: 'future', sailX: 45, sailWidth: 18, sailHeight: 10, deck: 32, pumpjet: true, bowPanel: true, markings: true },
  'SSN 989 ABYSSAL':    { family: 'future', sailX: 42, sailWidth: 21, sailHeight: 11, deck: 32, pumpjet: true, bowPanel: true, markings: true, glow: true },
  'WRAITH I':           { family: 'future', sailX: 47, sailWidth: 12, sailHeight: 9, deck: 34, pumpjet: true },
  'WRAITH II':          { family: 'future', sailX: 47, sailWidth: 13, sailHeight: 9, deck: 33, pumpjet: true, bowPanel: true },
  'WRAITH III':         { family: 'future', sailX: 48, sailWidth: 14, sailHeight: 8, deck: 33, pumpjet: true, bowPanel: true, markings: true },
  'WRAITH IV':          { family: 'future', sailX: 48, sailWidth: 15, sailHeight: 8, deck: 32, pumpjet: true, bowPanel: true, markings: true, glow: true }
};

export function hasVesselArtwork(name) {
  return Object.hasOwn(VESSEL_PROFILES, name);
}

function paintVessel(ctx, profile, friendly) {
  const { family, deck, sailX, sailWidth, sailHeight } = profile;
  const historical = family === 'fleet' || family === 'uboat';
  const color = friendly
    ? { light: '#b8c5b7', mid: '#758c86', dark: '#293f43', edge: '#1a3033' }
    : { light: '#a2b3ad', mid: '#637e7e', dark: '#253d43', edge: '#152b31' };

  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';

  // The aft planes, propulsor and sonar pod sit behind the hull.
  ctx.fillStyle = color.dark;
  ctx.beginPath();
  ctx.moveTo(20, 43); ctx.lineTo(12, 35); ctx.lineTo(15, 43);
  ctx.lineTo(6, 43); ctx.lineTo(6, 49); ctx.lineTo(13, 49);
  ctx.lineTo(11, 55); ctx.lineTo(20, 51); ctx.closePath(); ctx.fill();
  if (profile.tailPod) {
    ctx.beginPath(); ctx.moveTo(11, 34); ctx.quadraticCurveTo(10, 29, 15, 29);
    ctx.lineTo(23, 30); ctx.lineTo(28, 35); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = color.light; ctx.lineWidth = 0.6;
    ctx.beginPath(); ctx.moveTo(13, 30); ctx.lineTo(21, 31); ctx.stroke();
  }
  if (profile.pumpjet) {
    ctx.fillStyle = '#35494a';
    ctx.fillRect(4, 44, 9, 4);
    ctx.beginPath(); ctx.ellipse(5, 46, 3, 4, 0, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = '#91a5a0'; ctx.lineWidth = 0.6;
    ctx.beginPath(); ctx.ellipse(5, 46, 2, 3, 0, 0, Math.PI * 2); ctx.stroke();
  } else {
    ctx.fillStyle = '#555f55';
    ctx.fillRect(4, 45, 8, 2);
    ctx.fillStyle = '#9b9b78';
    ctx.beginPath(); ctx.ellipse(5, 43, 1, 4, 0.2, 0, Math.PI * 2); ctx.fill();
    ctx.beginPath(); ctx.ellipse(5, 49, 1, 4, 0.2, 0, Math.PI * 2); ctx.fill();
  }

  const hull = ctx.createLinearGradient(0, deck, 0, 58);
  hull.addColorStop(0, color.light);
  hull.addColorStop(0.2, color.mid);
  hull.addColorStop(0.55, '#4d6768');
  hull.addColorStop(1, color.dark);
  ctx.fillStyle = hull;
  ctx.strokeStyle = color.edge;
  ctx.lineWidth = 0.6;
  ctx.beginPath();
  ctx.moveTo(10, 45);
  if (historical) {
    ctx.quadraticCurveTo(16, 40, 26, deck + 2);
    ctx.lineTo(91, deck + 1);
    ctx.quadraticCurveTo(109, deck + 1, 119, deck - 4);
    ctx.lineTo(121, deck - 4);
    ctx.quadraticCurveTo(119, 49, 104, 55);
  } else {
    ctx.bezierCurveTo(21, deck + 2, 35, deck, 52, deck);
    ctx.lineTo(91, deck);
    ctx.bezierCurveTo(110, deck, 121, deck + 4, 121, 45);
    ctx.bezierCurveTo(121, 52, 108, 56, 90, 57);
  }
  ctx.lineTo(30, 57);
  ctx.quadraticCurveTo(17, 56, 10, 48);
  ctx.closePath(); ctx.fill(); ctx.stroke();

  ctx.save();
  ctx.clip();
  const lengthwise = ctx.createLinearGradient(10, 0, 121, 0);
  lengthwise.addColorStop(0, 'rgba(5,20,23,0.42)');
  lengthwise.addColorStop(0.18, 'rgba(5,20,23,0)');
  lengthwise.addColorStop(0.78, 'rgba(205,226,216,0.04)');
  lengthwise.addColorStop(1, 'rgba(8,24,28,0.32)');
  ctx.fillStyle = lengthwise; ctx.fillRect(10, 28, 112, 31);
  for (let i = 0; i < 260; i++) {
    const noise = Math.sin(i * 127.1 + sailX * 31.7) * 43758.5453;
    const x = 12 + (noise - Math.floor(noise)) * 109;
    const noiseY = Math.sin(i * 67.7 + sailWidth * 17.3) * 19341.331;
    const y = deck + 2 + (noiseY - Math.floor(noiseY)) * 22;
    ctx.fillStyle = i % 5 === 0 ? 'rgba(213,225,199,0.12)' : 'rgba(14,32,34,0.12)';
    ctx.fillRect(x, y, 0.35 + (i % 4) * 0.35, 0.25);
    if (historical && i % 27 === 0) {
      ctx.fillStyle = 'rgba(166,112,72,0.2)';
      ctx.fillRect(x, y, 0.6, 1.8 + (i % 3));
    }
  }
  ctx.restore();

  // Subtle plating and specular highlights follow the hull's curvature.
  ctx.strokeStyle = 'rgba(217,232,218,0.38)';
  ctx.lineWidth = 0.8;
  ctx.beginPath(); ctx.moveTo(24, deck + 3);
  ctx.quadraticCurveTo(72, deck + 1, 107, deck + 3); ctx.stroke();
  ctx.strokeStyle = 'rgba(10,27,32,0.32)';
  ctx.lineWidth = 1;
  ctx.beginPath(); ctx.moveTo(25, 52); ctx.quadraticCurveTo(68, 56, 104, 52); ctx.stroke();
  if (historical) {
    ctx.lineWidth = 0.35;
    for (let x = 33; x < 103; x += 14) {
      ctx.beginPath(); ctx.moveTo(x, 42); ctx.lineTo(x - 1, 52); ctx.stroke();
    }
  }
  if (profile.vents) {
    ctx.fillStyle = 'rgba(12,30,34,0.75)';
    for (let i = 0; i < profile.vents; i++) ctx.fillRect(25 + i * 5, deck + 5, 2.2, 1.1);
    ctx.strokeStyle = 'rgba(216,222,199,0.28)';
    ctx.beginPath(); ctx.moveTo(25, deck + 1); ctx.lineTo(104, deck + 1); ctx.stroke();
  }

  if (profile.bowPlanes) {
    ctx.fillStyle = color.dark;
    ctx.beginPath(); ctx.moveTo(96, 46); ctx.lineTo(108, 48);
    ctx.lineTo(101, 51); ctx.lineTo(93, 49); ctx.closePath(); ctx.fill();
  }
  if (profile.bowPanel) {
    ctx.strokeStyle = 'rgba(201,221,214,0.36)';
    ctx.lineWidth = 0.7;
    ctx.beginPath(); ctx.moveTo(103, 38); ctx.quadraticCurveTo(109, 45, 103, 53); ctx.stroke();
  }

  const sailTop = deck - sailHeight;
  const sail = ctx.createLinearGradient(0, sailTop, 0, deck + 2);
  sail.addColorStop(0, color.light); sail.addColorStop(1, color.dark);
  ctx.fillStyle = sail; ctx.strokeStyle = color.edge; ctx.lineWidth = 0.9;
  ctx.beginPath();
  ctx.moveTo(sailX - 3, deck + 2);
  ctx.lineTo(sailX, sailTop + (historical ? 3 : 1));
  ctx.quadraticCurveTo(sailX + 2, sailTop, sailX + 5, sailTop);
  ctx.lineTo(sailX + sailWidth - 4, sailTop);
  ctx.quadraticCurveTo(sailX + sailWidth, sailTop + 1, sailX + sailWidth + 2, deck + 2);
  ctx.closePath(); ctx.fill(); ctx.stroke();
  ctx.strokeStyle = 'rgba(226,235,222,0.5)'; ctx.lineWidth = 0.7;
  ctx.beginPath(); ctx.moveTo(sailX + 3, sailTop + 2);
  ctx.lineTo(sailX + sailWidth - 4, sailTop + 2); ctx.stroke();

  if (historical) {
    ctx.fillStyle = '#233b3d';
    ctx.fillRect(sailX + 3, sailTop + 3, sailWidth - 6, 2);
    for (let i = 0; i < 3; i++) ctx.fillRect(sailX + 4 + i * 4, sailTop + 6, 2.5, 1.7);
    if (profile.platform) {
      ctx.fillStyle = color.mid;
      ctx.fillRect(sailX - 5, sailTop + 7, 9, 2);
    }
  }
  ctx.strokeStyle = '#afc0b3'; ctx.lineWidth = 1;
  ctx.beginPath(); ctx.moveTo(sailX + 7, sailTop + 1); ctx.lineTo(sailX + 7, sailTop - 8);
  ctx.moveTo(sailX + 11, sailTop + 1); ctx.lineTo(sailX + 11, sailTop - 5); ctx.stroke();
  if (profile.sailPlanes) {
    ctx.fillStyle = color.mid;
    ctx.beginPath(); ctx.moveTo(sailX + sailWidth - 1, sailTop + 8);
    ctx.lineTo(sailX + sailWidth + 8, sailTop + 10);
    ctx.lineTo(sailX + sailWidth + 1, sailTop + 12); ctx.closePath(); ctx.fill();
  }
  if (profile.gun) {
    ctx.strokeStyle = color.light; ctx.lineWidth = 1;
    ctx.beginPath(); ctx.moveTo(profile.gun, deck); ctx.lineTo(profile.gun, deck - 4);
    ctx.lineTo(profile.gun + 9, deck - 5); ctx.stroke();
    ctx.fillStyle = color.mid; ctx.fillRect(profile.gun - 3, deck - 2, 7, 2);
  }
  if (profile.markings) {
    ctx.fillStyle = 'rgba(204,222,213,0.4)';
    ctx.fillRect(69, 39, 10, 1);
    ctx.fillRect(84, 39, 5, 1);
  }
  if (family === 'future') {
    ctx.strokeStyle = profile.glow ? '#a6f2f0' : 'rgba(152,206,205,0.65)';
    ctx.lineWidth = profile.glow ? 1.5 : 0.8;
    ctx.beginPath(); ctx.moveTo(26, 47); ctx.lineTo(81, 47); ctx.lineTo(98, 42); ctx.stroke();
    ctx.fillStyle = profile.glow ? '#9fe9ed' : '#81a8a6';
    ctx.fillRect(sailX + 5, sailTop + 5, 6, 2);
  }
}

export function createVesselRenderer(createCanvas = () => document.createElement('canvas')) {
  const sprites = new Map();
  return {
    draw(ctx, x, y, width, height, name, friendly) {
      if (!hasVesselArtwork(name)) throw new Error(`Missing vessel artwork: ${name}`);
      const key = `${friendly ? 'friendly' : 'enemy'}/${name}`;
      if (!sprites.has(key)) {
        const canvas = createCanvas();
        canvas.width = 384;
        canvas.height = 192;
        const sprite = canvas.getContext('2d');
        if (!sprite) throw new Error('Unable to create vessel artwork canvas');
        sprite.scale(3, 3);
        paintVessel(sprite, VESSEL_PROFILES[name], friendly);
        sprites.set(key, canvas);
      }
      ctx.save();
      if (!friendly) {
        ctx.translate(x + width, 0);
        ctx.scale(-1, 1);
        x = 0;
      }
      ctx.drawImage(sprites.get(key), x - width * 0.07, y - height * 0.65, width * 1.14, height * 1.65);
      ctx.restore();
    }
  };
}
