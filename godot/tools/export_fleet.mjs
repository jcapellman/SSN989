import { mkdirSync, writeFileSync } from 'node:fs';
import { CAMPAIGNS, MISSION_IDS } from '../../core.js';
import { VESSEL_PROFILES } from '../../vessels.js';

mkdirSync(new URL('../data/', import.meta.url), { recursive: true });
writeFileSync(new URL('../data/fleet.json', import.meta.url),
  `${JSON.stringify({ campaigns: CAMPAIGNS, missionIds: MISSION_IDS, profiles: VESSEL_PROFILES }, null, 2)}\n`);
