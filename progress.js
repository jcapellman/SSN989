const STORAGE_KEY = 'ssn989-progress';
const MAX_NUMBER = Number.MAX_SAFE_INTEGER;
const MAX_TEXT_LENGTH = 100;
const LEGACY_MISSIONS = ['escort', 'minefield', 'deep', 'volcanic'];

function storageOrDefault(storage) {
  try {
    return storage === undefined ? globalThis.localStorage : storage;
  } catch {
    return undefined;
  }
}

function field(object, name) {
  try {
    return object?.[name];
  } catch {
    return undefined;
  }
}

function object(value) {
  try {
    return value !== null && typeof value === 'object' && !Array.isArray(value) ? value : null;
  } catch {
    return null;
  }
}

function number(value, max = MAX_NUMBER) {
  return typeof value === 'number' && Number.isFinite(value)
    ? Math.min(max, Math.max(0, Math.floor(value)))
    : 0;
}

function text(value) {
  if (typeof value !== 'string') return undefined;
  const trimmed = value.trim();
  return trimmed.length > 0 && trimmed.length <= MAX_TEXT_LENGTH ? trimmed : undefined;
}

function array(value, convert) {
  try {
    if (!Array.isArray(value)) return [];
    const result = [];
    for (let i = 0; i < value.length; i++) {
      try {
        const item = convert(value[i]);
        if (item !== undefined) result.push(item);
      } catch {
        // Ignore malformed entries without discarding the other entries.
      }
    }
    return result;
  } catch {
    return [];
  }
}

function scoreRecord(record) {
  record = object(record);
  const score = field(record, 'score');
  const mission = text(field(record, 'mission'));
  const rawWhen = field(record, 'when');
  const when = typeof rawWhen === 'number' && Number.isFinite(rawWhen) && rawWhen >= 0
    ? number(rawWhen)
    : text(rawWhen);
  if (typeof score !== 'number' || !Number.isFinite(score) || score < 0 ||
      mission === undefined || when === undefined) return undefined;
  return { score: number(score), mission, when };
}

function unique(values) {
  return [...new Set(values)];
}

function topScores(values) {
  const seen = new Set();
  return values.filter(record => {
    const key = JSON.stringify([record.score, record.mission, record.when]);
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  }).sort((a, b) => b.score - a.score).slice(0, 10);
}

function sanitize(progress) {
  progress = object(progress);
  const upgrades = object(field(progress, 'upgrades'));
  const service = object(field(progress, 'service'));
  const completedMissions = unique(array(field(progress, 'completedMissions'), text));
  return {
    bestScore: number(field(progress, 'bestScore')),
    unlockedEra: number(field(progress, 'unlockedEra'), 2),
    credits: number(field(progress, 'credits')),
    upgrades: {
      hull: number(field(upgrades, 'hull')),
      sonar: number(field(upgrades, 'sonar')),
      torpedo: number(field(upgrades, 'torpedo'))
    },
    completedMissions,
    achievements: unique(array(field(progress, 'achievements'), text)),
    campaignNode: number(field(progress, 'campaignNode')),
    highScores: topScores(array(field(progress, 'highScores'), scoreRecord)),
    service: {
      missions: unique([
        ...array(field(service, 'missions'), text),
        ...completedMissions.filter(id => LEGACY_MISSIONS.includes(id)).map(id => `ww2/${id}`)
      ]),
      medals: unique(array(field(service, 'medals'), text))
    }
  };
}

function readProgress(storage) {
  try {
    const raw = storage.getItem(STORAGE_KEY);
    try {
      return { progress: sanitize(JSON.parse(raw)), readable: true };
    } catch {
      return { progress: sanitize(null), readable: true };
    }
  } catch {
    return { progress: sanitize(null), readable: false };
  }
}

export function loadProgress(storage) {
  return readProgress(storageOrDefault(storage)).progress;
}

export function saveProgress(progress, storage) {
  const target = storageOrDefault(storage);
  const saved = readProgress(target);
  const incoming = sanitize(progress);
  const rawCredits = field(object(progress), 'credits');
  const merged = {
    bestScore: Math.max(saved.progress.bestScore, incoming.bestScore),
    unlockedEra: Math.max(saved.progress.unlockedEra, incoming.unlockedEra),
    credits: typeof rawCredits === 'number' && Number.isFinite(rawCredits)
      ? number(rawCredits) : saved.progress.credits,
    upgrades: {
      hull: Math.max(saved.progress.upgrades.hull, incoming.upgrades.hull),
      sonar: Math.max(saved.progress.upgrades.sonar, incoming.upgrades.sonar),
      torpedo: Math.max(saved.progress.upgrades.torpedo, incoming.upgrades.torpedo)
    },
    completedMissions: unique([...saved.progress.completedMissions, ...incoming.completedMissions]),
    achievements: unique([...saved.progress.achievements, ...incoming.achievements]),
    campaignNode: Math.max(saved.progress.campaignNode, incoming.campaignNode),
    highScores: topScores([...saved.progress.highScores, ...incoming.highScores]),
    service: {
      missions: unique([...saved.progress.service.missions, ...incoming.service.missions]),
      medals: unique([...saved.progress.service.medals, ...incoming.service.medals])
    }
  };

  if (saved.readable) {
    try {
      target.setItem(STORAGE_KEY, JSON.stringify(merged));
    } catch {
      // Storage may be unavailable, disabled, or full.
    }
  }
  return merged;
}
