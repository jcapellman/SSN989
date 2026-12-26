export function createSoundSystem(createContext = () => {
  const AudioContextClass = window.AudioContext || window.webkitAudioContext;
  return AudioContextClass ? new AudioContextClass() : null;
}) {
  let context, master, music, effects, noiseBuffer, enabled = true, paused = false, volume = 0.7;

  function initialize() {
    if (context) return context;
    context = createContext();
    if (!context) return null;

    master = context.createGain();
    master.gain.value = enabled ? volume : 0;
    master.connect(context.destination);
    music = context.createGain();
    music.gain.value = paused ? 0.025 : 0.11;
    music.connect(master);
    effects = context.createGain();
    effects.gain.value = 0.72;
    effects.connect(master);

    const duration = 2;
    noiseBuffer = context.createBuffer(1, context.sampleRate * duration, context.sampleRate);
    const noise = noiseBuffer.getChannelData(0);
    for (let i = 0; i < noise.length; i++) noise[i] = Math.random() * 2 - 1;

    for (const [frequency, volume, type] of [[52, 0.24, 'sine'], [78, 0.075, 'triangle'], [104, 0.025, 'sine']]) {
      const oscillator = context.createOscillator();
      const gain = context.createGain();
      oscillator.type = type;
      oscillator.frequency.value = frequency;
      gain.gain.value = volume;
      oscillator.connect(gain);
      gain.connect(music);
      oscillator.start();
    }
    const swell = context.createOscillator();
    const swellDepth = context.createGain();
    swell.type = 'sine';
    swell.frequency.value = 0.055;
    swellDepth.gain.value = 0.025;
    swell.connect(swellDepth);
    swellDepth.connect(music.gain);
    swell.start();

    const current = context.createBufferSource();
    const filter = context.createBiquadFilter();
    const water = context.createGain();
    current.buffer = noiseBuffer;
    current.loop = true;
    filter.type = 'lowpass';
    filter.frequency.value = 340;
    water.gain.value = 0.018;
    current.connect(filter);
    filter.connect(water);
    water.connect(music);
    current.start();
    return context;
  }

  function envelope(gain, now, peak, duration) {
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(Math.max(peak, 0.0002), now + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
  }

  function tone(from, to, duration, type, volume, offset = 0) {
    const ctx = initialize();
    if (!ctx || !enabled) return;
    const now = ctx.currentTime + offset;
    const oscillator = ctx.createOscillator();
    const gain = ctx.createGain();
    oscillator.type = type;
    oscillator.frequency.setValueAtTime(from, now);
    oscillator.frequency.exponentialRampToValueAtTime(Math.max(to, 1), now + duration);
    envelope(gain, now, volume, duration);
    oscillator.connect(gain);
    gain.connect(effects);
    oscillator.start(now);
    oscillator.stop(now + duration + 0.03);
  }

  function noiseBurst(duration, volume, cutoff, offset = 0) {
    const ctx = initialize();
    if (!ctx || !enabled) return;
    const now = ctx.currentTime + offset;
    const source = ctx.createBufferSource();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();
    source.buffer = noiseBuffer;
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(cutoff, now);
    filter.frequency.exponentialRampToValueAtTime(Math.max(90, cutoff * 0.35), now + duration);
    envelope(gain, now, volume, duration);
    source.connect(filter);
    filter.connect(gain);
    gain.connect(effects);
    source.start(now);
    source.stop(now + duration + 0.03);
  }

  return {
    async start() {
      const ctx = initialize();
      if (ctx?.state === 'suspended') await ctx.resume();
    },
    toggle() {
      enabled = !enabled;
      if (context) master.gain.setTargetAtTime(enabled ? volume : 0, context.currentTime, 0.04);
      return enabled;
    },
    get enabled() { return enabled; },
    setVolume(value) {
      if (!Number.isFinite(value)) return;
      volume = Math.max(0, Math.min(1, value));
      if (context) master.gain.setTargetAtTime(enabled ? volume : 0, context.currentTime, 0.04);
    },
    setPaused(value) {
      paused = value;
      if (context) music.gain.setTargetAtTime(paused ? 0.025 : 0.11, context.currentTime, 0.3);
    },
    shot() {
      tone(440, 105, 0.18, 'sawtooth', 0.09);
      noiseBurst(0.13, 0.035, 1200);
    },
    explosion() {
      noiseBurst(0.72, 0.31, 880);
      tone(92, 28, 0.62, 'sine', 0.34);
      tone(620, 130, 0.32, 'triangle', 0.07, 0.025);
    },
    damage() {
      noiseBurst(0.34, 0.16, 420);
      tone(125, 48, 0.4, 'sine', 0.24);
    },
    ping() {
      tone(860, 540, 0.65, 'sine', 0.075);
      tone(1290, 980, 0.42, 'sine', 0.022, 0.018);
    },
    unlock() {
      tone(440, 660, 0.46, 'sine', 0.09);
      tone(554, 830, 0.52, 'sine', 0.07, 0.08);
      tone(659, 990, 0.6, 'sine', 0.06, 0.16);
    }
  };
}
