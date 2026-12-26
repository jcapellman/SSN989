const STORAGE_KEY = 'ssn989-progress';

function storageOrDefault(storage) {
  try {
    return storage === undefined ? globalThis.localStorage : storage;
  } catch {
    return undefined;
  }
}

function sanitize(progress) {
  if (!progress || typeof progress !== 'object' || Array.isArray(progress)) {
    return { bestScore: 0, unlockedEra: 0 };
  }

  function numberField(field, max) {
    try {
      const value = progress[field];
      return typeof value === 'number' && Number.isFinite(value)
        ? Math.min(max, Math.max(0, Math.floor(value)))
        : 0;
    } catch {
      return 0;
    }
  }

  return {
    bestScore: numberField('bestScore', Number.MAX_SAFE_INTEGER),
    unlockedEra: numberField('unlockedEra', 2)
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
  const merged = {
    bestScore: Math.max(saved.progress.bestScore, incoming.bestScore),
    unlockedEra: Math.max(saved.progress.unlockedEra, incoming.unlockedEra)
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
