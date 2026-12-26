export const ERAS = [
  { name: 'GATO CLASS', year: 1943, label: 'WORLD WAR II ERA', kills: 0, speed: 210, reload: 0.65 },
  { name: 'SKIPJACK CLASS', year: 1959, label: 'COLD WAR ERA', kills: 5, speed: 245, reload: 0.5 },
  { name: 'SEAWOLF CLASS', year: 1997, label: 'MODERN ERA', kills: 12, speed: 280, reload: 0.38 }
];

export function eraForKills(kills) {
  return [...ERAS].reverse().find(era => kills >= era.kills) || ERAS[0];
}

export function overlaps(a, b) {
  return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
}

export function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}
