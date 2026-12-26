import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProgress, saveProgress } from './progress.js';

const key = 'ssn989-progress';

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
    assert.deepEqual(loadProgress(memoryStorage(raw)), { bestScore: 0, unlockedEra: 0 });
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
  for (const [input, expected] of cases) {
    assert.deepEqual(loadProgress(memoryStorage(JSON.stringify(input))), expected);
  }
});

test('save persists independent maxima across calls and sessions', () => {
  const storage = memoryStorage();
  assert.deepEqual(saveProgress({ bestScore: 500, unlockedEra: 1 }, storage), { bestScore: 500, unlockedEra: 1 });
  assert.deepEqual(saveProgress({ bestScore: 100, unlockedEra: 2 }, storage), { bestScore: 500, unlockedEra: 2 });
  assert.deepEqual(saveProgress({ bestScore: 900, unlockedEra: 0 }, storage), { bestScore: 900, unlockedEra: 2 });
  const nextSession = memoryStorage(storage.values.get(key));
  assert.deepEqual(loadProgress(nextSession), { bestScore: 900, unlockedEra: 2 });
  assert.deepEqual(saveProgress({}, nextSession), { bestScore: 900, unlockedEra: 2 });
});

test('save sanitizes malformed input without reducing existing progress', () => {
  const storage = memoryStorage('{"bestScore":200,"unlockedEra":1}');
  assert.deepEqual(saveProgress({ bestScore: Infinity, unlockedEra: 2.8 }, storage), { bestScore: 200, unlockedEra: 2 });
  assert.deepEqual(saveProgress({ bestScore: NaN, unlockedEra: '2' }, storage), { bestScore: 200, unlockedEra: 2 });
  assert.deepEqual(saveProgress(null, storage), { bestScore: 200, unlockedEra: 2 });
  const withThrowingGetter = { get bestScore() { throw new Error('bad score'); }, unlockedEra: 2 };
  assert.deepEqual(saveProgress(withThrowingGetter, storage), { bestScore: 200, unlockedEra: 2 });
});

test('unavailable and throwing storage is handled without overwriting unread progress', () => {
  assert.deepEqual(loadProgress(null), { bestScore: 0, unlockedEra: 0 });
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 1 }, null), { bestScore: 10, unlockedEra: 1 });
  let writes = 0;
  const unreadable = { getItem() { throw new Error('denied'); }, setItem() { writes++; } };
  assert.deepEqual(loadProgress(unreadable), { bestScore: 0, unlockedEra: 0 });
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 1 }, unreadable), { bestScore: 10, unlockedEra: 1 });
  assert.equal(writes, 0);
  const full = { getItem: () => '{"bestScore":50,"unlockedEra":2}', setItem() { throw new Error('full'); } };
  assert.deepEqual(saveProgress({ bestScore: 10, unlockedEra: 0 }, full), { bestScore: 50, unlockedEra: 2 });
});

test('default localStorage is used and access failures are tolerated', () => {
  const descriptor = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
  try {
    const storage = memoryStorage();
    Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: storage });
    saveProgress({ bestScore: 123, unlockedEra: 1 });
    assert.deepEqual(loadProgress(), { bestScore: 123, unlockedEra: 1 });
    Object.defineProperty(globalThis, 'localStorage', { configurable: true, get() { throw new Error('denied'); } });
    assert.deepEqual(loadProgress(), { bestScore: 0, unlockedEra: 0 });
    assert.deepEqual(saveProgress({ bestScore: 1, unlockedEra: 0 }), { bestScore: 1, unlockedEra: 0 });
  } finally {
    if (descriptor) Object.defineProperty(globalThis, 'localStorage', descriptor);
    else delete globalThis.localStorage;
  }
});
