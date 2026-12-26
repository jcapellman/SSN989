const KEY = 'ssn989-options-v1';
const defaults = { volume: 70, visuals: 'full', haptics: true };

function storage() {
  try { return globalThis.localStorage; } catch { return null; }
}

export function loadOptions(store = storage()) {
  try {
    const saved = JSON.parse(store?.getItem(KEY) || '{}') || {};
    return {
      volume: Number.isFinite(saved.volume) ? Math.max(0, Math.min(100, saved.volume)) : defaults.volume,
      visuals: saved.visuals === 'reduced' ? 'reduced' : 'full',
      haptics: typeof saved.haptics === 'boolean' ? saved.haptics : defaults.haptics
    };
  } catch {
    return { ...defaults };
  }
}

export function createOptions(audio, doc = document) {
  const options = loadOptions();
  const volume = doc.querySelector('#volume');
  const visuals = doc.querySelector('#visual-effects');
  const haptics = doc.querySelector('#haptics');
  const fullscreen = doc.querySelector('#fullscreen');
  volume.value = String(options.volume);
  visuals.value = options.visuals;
  haptics.checked = options.haptics;
  audio.setVolume(options.volume / 100);
  function save() {
    try { storage()?.setItem(KEY, JSON.stringify(options)); } catch {}
  }
  volume.addEventListener('input', () => {
    options.volume = Math.max(0, Math.min(100, Number(volume.value) || 0));
    audio.setVolume(options.volume / 100);
    save();
  });
  visuals.addEventListener('change', () => {
    options.visuals = visuals.value === 'reduced' ? 'reduced' : 'full';
    save();
  });
  haptics.addEventListener('change', () => {
    options.haptics = haptics.checked;
    save();
  });
  fullscreen.addEventListener('click', async () => {
    try {
      if (doc.fullscreenElement) {
        await doc.exitFullscreen();
      } else {
        await doc.querySelector('.game-frame').requestFullscreen();
        try { await globalThis.screen?.orientation?.lock?.('landscape'); } catch {}
      }
    } catch {}
  });
  doc.addEventListener('fullscreenchange', () => {
    const active = Boolean(doc.fullscreenElement);
    fullscreen.setAttribute('aria-pressed', String(active));
    fullscreen.textContent = active ? 'EXIT FULLSCREEN' : 'FULLSCREEN';
    if (!active) {
      try { globalThis.screen?.orientation?.unlock?.(); } catch {}
    }
  });
  return {
    get reducedEffects() { return options.visuals === 'reduced'; },
    vibrate(pattern) {
      if (options.haptics) {
        try { globalThis.navigator?.vibrate?.(pattern); } catch {}
      }
    }
  };
}
