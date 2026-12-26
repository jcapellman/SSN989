import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CAMPAIGNS, MISSION_IDS } from '../core.js';

test('native fleet archive stays synchronized with browser campaigns', () => {
  const data = JSON.parse(readFileSync(new URL('./data/fleet.json', import.meta.url), 'utf8'));
  assert.deepEqual(data, { campaigns: CAMPAIGNS, missionIds: MISSION_IDS });
});

test('Android export includes the JSON archive', () => {
  const preset = readFileSync(new URL('./export_presets.cfg', import.meta.url), 'utf8');
  assert.match(preset, /include_filter="\*\.json"/);
  assert.match(preset, /platform="Android"/);
});
