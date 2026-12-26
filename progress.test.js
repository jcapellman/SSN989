import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProgress, saveProgress } from './progress.js';

const key = 'ssn989-progress';

function expected(fields = {}) {
  return {
    bestScore: 0,
    unlockedEra: 0,
    credits: 0,
    upgrades: { hull: 0, sonar: 0, torpedo: 0 },
    completedMissions: [],
    achievements: [],
    campaignNode: 0,
    highScores: [],
    service: { missions: (fields.completedMissions || []).filter(id => ['escort', 'minefield', 'deep', 'volcanic'].includes(id)).map(id => `ww2/${id}`), medals: [] },
    ...fields
  };
}

function memoryStorage(initial) {
  const values = new Map(initial === undefined ? [] : [[key, initial]]);
  return {
    getItem: name => values.get(name) ?? null,
    setItem: (name, value) => values.set(name, value),
    values
  };
}

test('new or malformed stored data loads defaults', () => {
  for (const raw of [undefined, '', '{broken', 'null', '[]', '"text"', '42']) {
    assert.deepEqual(loadProgress(memoryStorage(raw)), expected());
  }
});

test('stored fields are independently sanitized and bounded', () => {
  const cases = [
    [{ bestScore: 149.9, unlockedEra: 1.9 }, { bestScore: 149, unlockedEra: 1 }],
    [{ bestScore: -10, unlockedEra: 100 }, { bestScore: 0, unlockedEra: 2 }],
    [{ bestScore: '100', unlockedEra: null }, { bestScore: 0, unlockedEra: 0 }],
    [{ bestScore: 1e100, unlockedEra: -3 }, { bestScore: Number.MAX_SAFE_INTEGER, unlockedEra: 0 }],
    [{ bestScore: 600, extra: true }, { bestScore: 600, unlockedEra: 0 }]
  ];
  for (const [input, fields] of cases) {
    assert.deepEqual(loadProgress(memoryStorage(JSON.stringify(input))), expected(fields));
  }
});

test('save persists independent maxima across calls and sessions', () => {
  const storage = memoryStorage();
  assert.deepEqual(saveProgress({ bestScore: 500, unlockedEra: 1 }, storage), expected({ bestScore: 500, unlockedEra: 1 }));
  assert.deepEqual(saveProgress({ bestScore: 100, unlockedEra: 2 }, storage), expected({ bestScore: 500, unlockedEra: 2 }));
  assert.deepEqual(saveProgress({ bestScore: 900, unlockedEra: 0 }, storage), expected({ bestScore: 900, unlockedEra: 2 }));
  const nextSession = memoryStorage(storage.values.get(key));
  assert.deepEqual(loadProgress(nextSession), expected({ bestScore: 900, unlockedEra: 2 }));
  assert.deepEqual(saveProgress({}, nextSession), expected({ bestScore: 900, unlockedEra: 2 }));
});

test('save sanitizes malformed input without reducing existing progress', () => {
  const storage = memoryStorage('{"bestScore":200,"unlockedEra":1}');
  assert.deepEqual(saveProgress({ bestScore: Infinity, unlockedEra: 2.8 }, storage), expected({ bestScore: 200, unlockedEra: 2 }));
  assert.deepEqual(saveProgress({ bestScore: NaN, unlockedEra: '2' }, storage), expected({ bestScore: 200, unlockedEra: 2 }));
  assert.deepEqual(saveProgress(null, storage), expected({ bestScore: 200, unlockedEra: 2 }));
  const withThrowingGetter = { get bestScore() { throw new Error('bad score'); }, unlockedEra: 2 };
  assert.deepEqual(saveProgress(withThrowingGetter, storage), expected({ bestScore: 200, unlockedEra: 2 }));
});

test('unavailable and throwing storage is handled without overwriting unread progress', () => {
  assert.deepEqual(loadProgress(null), expected());
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 1 }, null), expected({ bestScore: 10, unlockedEra: 1 }));
  let writes = 0;
  const unreadable = { getItem() { throw new Error('denied'); }, setItem() { writes++; } };
  assert.deepEqual(loadProgress(unreadable), expected());
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 1 }, unreadable), expected({ bestScore: 10, unlockedEra: 1 }));
  assert.equal(writes, 0);
  const full = { getItem: () => '{"bestScore":50,"unlockedEra":2}', setItem() { throw new Error('full'); } };
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 0 }, full), expected({ bestScore: 50, unlockedEra: 2 }));
});

test('default localStorage is used and access failures are tolerated', () => {
  const descriptor = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
  try {
    const storage = memoryStorage();
    Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: storage });
    saveProgress({ bestScore: 123, unlockedEra: 1 });
    assert.deepEqual(loadProgress(), expected({ bestScore: 123, unlockedEra: 1 }));
    Object.defineProperty(globalThis, 'localStorage', { configurable: true, get() { throw new Error('denied'); } });
    assert.deepEqual(loadProgress(), expected());
    assert.deepEqual(saveProgress({ bestScore: 1, unlockedEra: 0 }), expected({ bestScore: 1, unlockedEra: 0 }));
  } finally {
    if (descriptor) Object.defineProperty(globalThis, 'localStorage', descriptor);
    else delete globalThis.localStorage;
  }
});

test('old saves migrate and partial saves preserve campaign purchases and unlocks', () => {
  const storage = memoryStorage('{"bestScore":400,"unlockedEra":1}');
  assert.deepEqual(loadProgress(storage), expected({ bestScore: 400, unlockedEra: 1 }));
  assert.deepEqual(saveProgress({
    credits: 150, upgrades: { hull: 2, sonar: 1 }, campaignNode: 2,
    completedMissions: ['escort'], achievements: ['first-win']
  }, storage), expected({
    bestScore: 400, unlockedEra: 1, credits: 150,
    upgrades: { hull: 2, sonar: 1, torpedo: 0 }, campaignNode: 2,
    completedMissions: ['escort'], achievements: ['first-win']
  }));
  const purchased = saveProgress({
    credits: 35, upgrades: { hull: 1, torpedo: 1 }, campaignNode: 1,
    completedMissions: ['escort', 'minefield'], achievements: ['first-win', 'collector']
  }, storage);
  assert.deepEqual(purchased, expected({
    bestScore: 400, unlockedEra: 1, credits: 35,
    upgrades: { hull: 2, sonar: 1, torpedo: 1 }, campaignNode: 2,
    completedMissions: ['escort', 'minefield'], achievements: ['first-win', 'collector']
  }));
  assert.deepEqual(saveProgress({ bestScore: 500 }, storage), { ...purchased, bestScore: 500 });
  assert.deepEqual(loadProgress(memoryStorage(storage.values.get(key))), { ...purchased, bestScore: 500 });
});

test('campaign fields and leaderboard records are sanitized independently', () => {
  const storage = memoryStorage(JSON.stringify({
    credits: -10, campaignNode: 3.9,
    upgrades: { hull: 2.8, sonar: -1, torpedo: 1e100, other: 2 },
    completedMissions: [' escort ', '', ' '.repeat(3), 'x'.repeat(101), 3, 'escort'],
    achievements: ['winner', null, 'winner', ' deep '],
    highScores: [
      { score: 50.8, mission: ' escort ', when: ' today ', extra: true },
      { score: -1, mission: 'escort', when: 'today' },
      { score: 50, mission: '', when: 'today' },
      { score: 50, mission: 'escort', when: null },
      { score: '50', mission: 'escort', when: 'today' },
      { score: 80, mission: 'deep', when: 1234 }
    ]
  }));
  assert.deepEqual(loadProgress(storage), expected({
    credits: 0, campaignNode: 3,
    upgrades: { hull: 2, sonar: 0, torpedo: Number.MAX_SAFE_INTEGER },
    completedMissions: ['escort'], achievements: ['winner', 'deep'],
    highScores: [
      { score: 80, mission: 'deep', when: 1234 },
      { score: 50, mission: 'escort', when: 'today' }
    ]
  }));
});

test('leaderboard merges, deduplicates, sorts and retains only ten records', () => {
  const storage = memoryStorage();
  const entries = Array.from({ length: 14 }, (_, score) => ({
    score, mission: 'escort', when: `time-${score}`
  }));
  saveProgress({ highScores: entries.slice(0, 7) }, storage);
  const scores = saveProgress({ highScores: entries.slice(5) }, storage).highScores;
  assert.deepEqual(scores, entries.slice(4).reverse());
  assert.deepEqual(saveProgress({ highScores: scores }, storage).highScores, scores);
  assert.deepEqual(loadProgress(storage).highScores, scores);
});

test('malformed and throwing campaign fields do not erase readable saved data', () => {
  const storage = memoryStorage(JSON.stringify(expected({
    credits: 20, campaignNode: 3, upgrades: { hull: 2, sonar: 1, torpedo: 0 },
    completedMissions: ['escort'], achievements: ['winner'],
    highScores: [{ score: 100, mission: 'escort', when: 'today' }]
  })));
  const before = loadProgress(storage);
  const input = {
    get credits() { throw new Error('credits'); },
    get upgrades() { throw new Error('upgrades'); },
    completedMissions: 'escort',
    achievements: [null, '', 'x'.repeat(101)],
    highScores: [{ get score() { throw new Error('score'); }, mission: 'deep', when: 'today' }],
    campaignNode: NaN
  };
  assert.deepEqual(saveProgress(input, storage), before);
  assert.deepEqual(loadProgress(storage), before);
  assert.deepEqual(saveProgress({ credits: -3 }, storage), { ...before, credits: 0 });

  let writes = 0;
  const unreadable = { getItem() { throw new Error('denied'); }, setItem() { writes++; } };
  assert.deepEqual(saveProgress({ credits: 40, achievements: ['winner'] }, unreadable),
    expected({ credits: 40, achievements: ['winner'] }));
  assert.equal(writes, 0);
});
