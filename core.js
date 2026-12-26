export const ERAS = [
  { name: 'GATO CLASS', year: 1943, label: 'WORLD WAR II ERA', kills: 0, speed: 210, reload: 0.65 },
  { name: 'SKIPJACK CLASS', year: 1959, label: 'COLD WAR ERA', kills: 5, speed: 245, reload: 0.5 },
  { name: 'SEAWOLF CLASS', year: 1997, label: 'MODERN ERA', kills: 12, speed: 280, reload: 0.38 }
];

export const CAMPAIGNS = [
  {
    id: 'ww2', name: 'WORLD WAR II', years: '1939–1945',
    commander: 'Elias Morgan', relationship: 'The first captain',
    fleet: [
      {
        year: 1939, speed: 210, reload: 0.65,
        player: { name: 'SARGO CLASS', detail: 'USS Sargo entered service in February 1939.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/s/sargo-i.html' },
        enemy: { name: 'TYPE VIIB', detail: 'An early German Type VII U-boat, in service before the war.', source: 'https://uboat.net/boats/u47.htm' }
      },
      {
        year: 1942, speed: 218, reload: 0.62,
        player: { name: 'GATO CLASS', detail: 'USS Gato was commissioned at the end of 1941.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/g/gato-i.html' },
        enemy: { name: 'TYPE VIIC', detail: 'The most numerous Type VII variant entered service in 1940.', source: 'https://uboat.net/boats/u69.html' }
      },
      {
        year: 1944, speed: 226, reload: 0.59,
        player: { name: 'BALAO CLASS', detail: 'USS Balao was commissioned in February 1943.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/b/balao.html' },
        enemy: { name: 'TYPE VIIC/41', detail: 'A strengthened Type VII variant; U-292 entered active service in 1944.', source: 'https://uboat.net/boats/u292.html' }
      },
      {
        year: 1945, speed: 234, reload: 0.56,
        player: { name: 'TENCH CLASS', detail: 'USS Tench was commissioned in 1944 and began her first patrol in 1945.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/t/tench.html' },
        enemy: { name: 'TYPE VIIC/41', detail: 'The improved Type VII remains the principal patrol threat.', source: 'https://www.zukunft-braucht-erinnerung.de/u-boot-typ-vii/' },
        boss: { name: 'TYPE XXI', detail: 'A rare late-war opponent: U-2511 made one patrol in 1945.', source: 'https://uboat.net/boats/u2511.htm' }
      }
    ],
    goals: { escort: 55, minefield: 8, deep: 15, volcanic: 3 },
    ability: 'SILENT RUNNING', abilityDescription: 'Move slowly and evade surface depth-charge searches for 6 seconds.',
    story: 'Elias begins a family tradition beneath the Atlantic. His patrol log will pass to the next generation.',
    missions: [
      'Guard a convoy through contested Atlantic waters.',
      'Clear mines blocking the fleet’s coastal approach.',
      'Hunt the enemy flagship before it reaches the convoy.',
      'Recover a lost research crew’s capsules from dangerous waters.'
    ]
  },
  {
    id: 'coldwar', name: 'COLD WAR', years: '1947–1989',
    commander: 'Daniel Morgan', relationship: 'Elias’s son',
    fleet: [
      {
        year: 1947, speed: 245, reload: 0.5,
        player: { name: 'TENCH CLASS', detail: 'USS Cutlass remained in service after 1945, including operations in 1947.', source: 'https://www.history.navy.mil/content/history/nhhc/research/histories/ship-histories/danfs/c/cutlass-ss-478.html' },
        enemy: { name: 'S CLASS', detail: 'The Soviet S-class diesel-electric boats served during and after World War II.', source: 'https://en.wikipedia.org/wiki/Soviet_S-class_submarine' }
      },
      {
        year: 1956, speed: 253, reload: 0.48,
        player: { name: 'NAUTILUS', detail: 'USS Nautilus was the first nuclear-powered submarine, commissioned in 1954.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/n/nautilus-ssn-571-iv.html' },
        enemy: { name: 'WHISKEY CLASS', detail: 'The Soviet Project 613 diesel-electric boats entered service in the early 1950s.', source: 'https://en.wikipedia.org/wiki/Whiskey-class_submarine' }
      },
      {
        year: 1969, speed: 261, reload: 0.46,
        player: { name: 'STURGEON CLASS', detail: 'USS Sturgeon was commissioned in 1967.', source: 'https://www.history.navy.mil/content/history/nhhc/research/histories/ship-histories/danfs/s/sturgeon-iii.html' },
        enemy: { name: 'VICTOR I CLASS', detail: 'Soviet Project 671 nuclear attack submarines entered service in 1967.', source: 'https://en.wikipedia.org/wiki/Victor-class_submarine' }
      },
      {
        year: 1989, speed: 269, reload: 0.44,
        player: { name: 'LOS ANGELES CLASS', detail: 'USS Los Angeles was commissioned in 1976.', source: 'https://www.history.navy.mil/research/histories/ship-histories/danfs/l/los-angeles--ssn-688--iv.html' },
        enemy: { name: 'VICTOR III CLASS', detail: 'Soviet Project 671RTM boats entered service in 1979.', source: 'https://en.wikipedia.org/wiki/Victor-class_submarine' }
      }
    ],
    goals: { escort: 60, minefield: 9, deep: 16, volcanic: 3 },
    ability: 'BURST SPEED', abilityDescription: 'Move faster for 4 seconds to escape or intercept.',
    story: 'Daniel inherits his father’s patrol log. Its final entry reads: “Bring your crew home.” He serves as the submarine fleet enters the nuclear age.',
    missions: [
      'Escort a research convoy through Arctic patrol lines.',
      'Open a safe channel through a newly discovered minefield.',
      'Track a hostile submarine group and its flagship.',
      'Recover research capsules before the opposition arrives.'
    ]
  },
  {
    id: 'modern', name: 'MODERN', years: '1998–2022',
    commander: 'Maya Morgan', relationship: 'Daniel’s daughter',
    fleet: [
      {
        year: 1998, speed: 280, reload: 0.38,
        player: { name: 'SEAWOLF CLASS', detail: 'USS Seawolf was commissioned in 1997.', source: 'https://www.navy.mil/Resources/Fact-Files/Display-FactFiles/Article/2169558/attack-submarines-ssn/' },
        enemy: { name: 'AKULA I CLASS', detail: 'Project 971 Akula boats entered service with the Soviet Navy in the 1980s.', source: 'https://en.wikipedia.org/wiki/Akula-class_submarine' }
      },
      {
        year: 2006, speed: 286, reload: 0.36,
        player: { name: 'VIRGINIA CLASS', detail: 'USS Virginia was commissioned in 2004.', source: 'https://www.navy.mil/Resources/Fact-Files/Display-FactFiles/Article/2169558/attack-submarines-ssn/' },
        enemy: { name: 'IMPROVED AKULA', detail: 'Improved Project 971 boats entered service beginning in the 1990s.', source: 'https://en.wikipedia.org/wiki/Akula-class_submarine' }
      },
      {
        year: 2016, speed: 292, reload: 0.34,
        player: { name: 'VIRGINIA BLOCK III', detail: 'The Block III boats introduced a revised bow and sonar array.', source: 'https://www.navy.mil/Resources/Fact-Files/Display-FactFiles/Article/2169558/attack-submarines-ssn/' },
        enemy: { name: 'YASEN CLASS', detail: 'Severodvinsk, the first Project 885 boat, entered service in 2014.', source: 'https://en.wikipedia.org/wiki/Russian_submarine_Severodvinsk' }
      },
      {
        year: 2022, speed: 298, reload: 0.32,
        player: { name: 'VIRGINIA BLOCK IV', detail: 'USS Vermont, the first Block IV boat, was commissioned in 2020.', source: 'https://www.navy.mil/Press-Office/News-Stories/display-news/Article/2283707/uss-vermont-becomes-latest-virginia-class-fast-attack-submarine-in-service/' },
        enemy: { name: 'YASEN-M CLASS', detail: 'The Project 885M submarine Kazan was commissioned in 2021.', source: 'https://www.janes.com/defence-intelligence-insights/defence-news/russian-navy-commissions-project-885m-submarine-kazan' }
      }
    ],
    goals: { escort: 65, minefield: 10, deep: 17, volcanic: 4 },
    ability: 'TOWED ARRAY', abilityDescription: 'Reveal mines and mark hidden hunters for 8 seconds.',
    story: 'Maya carries the family log into a new century. Daniel’s note reads: “Listen before you strike.”',
    missions: [
      'Protect a scientific convoy from a modern submarine threat.',
      'Use advanced sensors to clear a coastal mine barrier.',
      'Find the enemy flagship among stealthy hunters.',
      'Retrieve research capsules from an active trench.'
    ]
  },
  {
    id: 'future', name: 'POST-MODERN', years: '2045–2052',
    commander: 'Avery Morgan', relationship: 'Maya’s child',
    fleet: [
      { year: 2045, speed: 300, reload: 0.35, player: { name: 'ORCA FLIGHT I', detail: 'Fictional future crewed attack submarine.' }, enemy: { name: 'WRAITH I', detail: 'Fictional autonomous hunter submarine, supported by drones.' } },
      { year: 2047, speed: 306, reload: 0.33, player: { name: 'ORCA FLIGHT II', detail: 'Fictional upgrade to the Orca.' }, enemy: { name: 'WRAITH II', detail: 'Fictional improved autonomous hunter, supported by drones.' } },
      { year: 2049, speed: 312, reload: 0.31, player: { name: 'ORCA FLIGHT III', detail: 'Fictional upgrade to the Orca.' }, enemy: { name: 'WRAITH III', detail: 'Fictional advanced autonomous hunter, supported by drones.' } },
      { year: 2052, speed: 318, reload: 0.29, player: { name: 'SSN 989 ABYSSAL', detail: 'Fictional prototype with an experimental Quantum Pulse.' }, enemy: { name: 'WRAITH IV', detail: 'Fictional next-generation hunter, supported by drones.' }, ability: { name: 'QUANTUM PULSE', description: 'Release an expanding pulse that destroys nearby depth charges and damages hostiles.' } }
    ],
    goals: { escort: 70, minefield: 11, deep: 18, volcanic: 4 },
    ability: 'DRONE DECOY', abilityDescription: 'Steer a decoy with movement controls for 8 seconds; your submarine holds position.',
    story: 'Avery inherits Maya’s log, marked: “Technology changes. The duty does not.” Autonomous threats now spread across the ocean.',
    missions: [
      'Shield an autonomous convoy from hostile underwater craft.',
      'Clear a remotely deployed coastal minefield.',
      'Defeat an autonomous hunter group and its flagship.',
      'Recover research capsules from an unstable trench.'
    ]
  }
];

export const MISSION_IDS = ['escort', 'minefield', 'deep', 'volcanic'];
export const MEDALS = {
  victory: 'Patrol Commendation',
  unscathed: 'Untouched Hull',
  protector: 'Convoy Guardian',
  hunter: 'Flagship Hunter',
  collector: 'Recovery Medal'
};

export function serviceRank(completed) {
  return ['Ensign', 'Lieutenant Junior Grade', 'Lieutenant', 'Lieutenant Commander', 'Commander'][Math.min(4, completed)];
}

export function campaignUnlocked(service, index) {
  return index === 0 || CAMPAIGNS.slice(0, index).every(campaign =>
    MISSION_IDS.every(id => service.missions.includes(`${campaign.id}/${id}`)));
}

export function missionUnlocked(service, campaignId, index) {
  return index === 0 || MISSION_IDS.slice(0, index).every(id => service.missions.includes(`${campaignId}/${id}`));
}

export function eraForKills(kills) {
  return [...ERAS].reverse().find(era => kills >= era.kills) || ERAS[0];
}

export function overlaps(a, b) {
  return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
}

export function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}
