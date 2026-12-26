import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CAMPAIGNS, MISSION_IDS } from '../core.js';
import { VESSEL_PROFILES } from '../vessels.js';

test('native fleet archive stays synchronized with browser campaigns', () => {
  const data = JSON.parse(readFileSync(new URL('./data/fleet.json', import.meta.url), 'utf8'));
  assert.deepEqual(data, { campaigns: CAMPAIGNS, missionIds: MISSION_IDS, profiles: VESSEL_PROFILES });
  for (const campaign of CAMPAIGNS) {
    for (const stage of campaign.fleet) {
      for (const role of ['player', 'enemy', 'boss']) {
        if (stage[role]) assert.ok(VESSEL_PROFILES[stage[role].name], `Missing model for ${stage[role].name}`);
      }
    }
  }
});

test('Android export includes the JSON archive', () => {
  const preset = readFileSync(new URL('./export_presets.cfg', import.meta.url), 'utf8');
  assert.match(preset, /include_filter="\*\.json"/);
  assert.match(preset, /platform="Android"/);
});
