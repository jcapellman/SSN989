# SSN 989: Silent Running

A side-scrolling submarine arcade game following four generations of the
Morgan family from World War II into the near future.

## Native Android 3D prototype

The separate [`godot/`](godot/) project is a Godot 4.4.1 3D vertical slice.
Open `godot/project.godot` in Godot and run the project, or run
`godot --path godot` after importing the project. The illustrated menu shows
the active mission and your native service record. It links to the full fleet archive and
the first WWII escort mission only. Class-specific 3D models use approximate
length/beam ratios, shaped hull sections, deck guns, railings, flood vents,
masts, dive planes, missile hatches, propellers, and pump-jet shrouds.
The archive rotates each model for inspection. Equipment reflects representative
service-era fits, not exact blueprints or every boat's refit. Other archive entries are
informational and are not playable in the native prototype.

The native Android game supports both landscape orientations, not portrait.
On desktop, use WASD or the arrow keys to steer and change depth, Space to
fire, Q for sonar, F for silent running, and P to pause. The 3D patrol uses
a side-scrolling view: steer horizontally or change depth, and intercept
U-boats approaching from the right. On a touchscreen,
drag on the left to steer and hold FIRE on the right; use the onscreen sonar,
silent-running, and pause buttons. WWII torpedoes travel straight ahead:
match a U-boat's depth before firing.
The patrol carries 24 torpedoes, with a three-second interval between launches;
the HUD shows remaining ammunition and reload status.
Stop enemy boats before three pass the convoy and survive 55 seconds.
U-boats launch straight-running steel-gray torpedoes to the left at their own depth;
change depth to avoid their path.
They reload in 2.5–3.5 seconds. Ramming a submarine costs 80 hull points, even
while temporarily protected from weapon damage.
Weapon hits and submarine collisions produce a small, brief explosion on the
player's hull that follows the boat and freezes while paused.
Destroyed boats produce an animated explosion sprite and break into their actual
hull and fitting meshes. Water drag slows the wreckage; heavy hull sections sink,
lighter fittings drift upward, and all fragments expire. These are bounded visual
effects, not a full fluid/rigid-body simulation, and do not affect collisions.
Sinkings reveal your last position to the Luftwaffe: a three-second warning
precedes a bomber pass above the water dropping three bombs around that location. Move away
before they arrive. Air responses are rate-limited and remain dangerous during
silent running. A positional propeller-engine loop accompanies the bomber,
with a separate falling-whistle sound for each bomb release.
This mechanic belongs to the game's alternate-history scenario,
not a claim about real 1939 submarine operations.
The scrolling seabed includes layered sediment, rippled sand, rock shelves,
instanced pebbles and kelp, and wreck fragments.
Fleet hulls and fittings use mapped steel details; the seabed uses a mapped sand
texture, and the water combines a mapped surface texture with animated ripples.
Steel and sand have shader-based surface relief; moving caustic light, sunbeams,
and suspended particles add underwater atmosphere.
The surface has a moonlit sky with drifting clouds, cool directional light,
and procedurally bump-shaded lunar craters.
Underwater light shafts sway and shimmer with the wave animation; sky and beam
animation and the bomber engine pause with gameplay.
Every submarine has animated screws or pump-jet rotors and rising bubble wakes,
in combat and in the archive. Silent running reduces player propulsion effects;
pausing freezes propellers and bubbles with the patrol.
Sonar labels enemies for seven seconds; silent running halves your speed and
prevents new depth charges for six seconds.

Native best scores, escort victories, and settings are stored separately from
browser progress; there is no automatic save migration. The fleet archive is
organized by era and lists player and enemy vessels with historical sources and
3D model previews.
The surface ship is represented by an M1935 minesweeper in the playable WWII
patrol. It travels across gently moving waves with a trailing surface wake.
The archive also previews a 1970s Krivak I frigate, an Udaloy I
destroyer, and a fictional future escort. These are representative class
silhouettes, not exact individual refits; the Krivak did not exist in 1947.
Only the WWII mission is playable. Depth charges launch from the moving
escort's stern and detonate on contact with the player or scrolling seabed;
their timing remains an arcade abstraction. Both sides' torpedoes have animated
propellers, bubble wakes, and launch and running sounds. Their representative
WWII speeds use the same compressed arcade scale: 8.75 and 8 knots submerged
for the Sargo and Type VIIB, and 46 and 44 knots for the Mark 14 and G7a
torpedoes at their high-speed settings. The gray torpedo finishes are
representative, not exact individual wartime paint schemes. Movement,
range, reloads, and scenery remain arcade abstractions rather than a simulator.
Future craft have flattened hulls, swept wings, external modules and emissive
reactor/energy details; they are deliberately fictional, not historical designs.
Settings control synthesized music, sound effects, and optional Android haptic
feedback. The native prototype does not yet include browser campaign progression
or medals.

For Android, install Godot 4.4.1 export templates, OpenJDK 17, and the Android
SDK as described in the [Godot Android export guide](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_android.html).
Configure the editor's Java and Android SDK paths, then export the included
`Android` preset as a debug APK. Google Play distribution requires additional
release signing, current target API compliance, and an Android App Bundle.
Android export and physical-device performance have not yet been verified.

### Build a test APK with GitHub Actions

The [Android test APK workflow](.github/workflows/android-apk.yml) builds the native
prototype on pushes and pull requests that change the game or workflow. Once the
workflow is on the default branch, you can also open **Actions > Android test APK >
Run workflow** and choose a branch. It installs Godot 4.4.1, Android SDK tools, and
Java 17, runs the browser/archive and native smoke tests, and verifies the APK's
debug signature. No repository secrets are required.

Open a successful run, download **ssn989-android-debug-\<run number\>** under
**Artifacts**, and extract the ZIP. Transfer `ssn989-debug.apk` to your Android
device, open it, and allow installation from that source when prompted.
Alternatively, install over USB with `adb install ssn989-debug.apk`. Artifacts
expire after 14 days and include a SHA-256 checksum.

The APK supports ARM64 devices and x86_64 emulators, not older 32-bit-only phones.
Each run generates a new debug signing key: uninstall an earlier prototype build
before installing a new one if Android reports a signature conflict. Uninstalling
removes the native save. These are test builds, not Play Store releases; successful
export does not establish device performance or rendering quality.

To run the native smoke tests with Godot installed:

```sh
godot --headless --path godot --import
godot --headless --path godot --script res://tests/smoke.gd
```

The native archive uses campaign data from `core.js` and vessel profiles from
`vessels.js`; after changing either, run `node godot/tools/export_fleet.mjs`
and commit the updated JSON.

## Play

Serve this directory over HTTP, for example:

```sh
npm start
```

Install Node.js if needed, then run `npm start` from this directory in Windows
or WSL. The server uses Node.js built-ins and requires no Python or npm package
install. It listens at <http://localhost:8000>.

The game uses original Web Audio synthesis for its low underwater music bed,
sonar pings, torpedo launches, hull hits, and explosions. Press **SOUND ON**
to mute or restore audio. Sound starts after you begin a patrol to comply with
mobile browser audio policies.

Open <http://localhost:8000>. Move with WASD or the arrow keys, hold Space
to fire, and press P or use the pause button to pause and resume. Touch
controls are overlaid on the game for touch devices. Your patrol ends when
your hull integrity reaches zero. Surface caustics, drifting silt, light
shafts, textured parallax seabeds, wrecks, surface ships, wakes, and blast
effects are rendered in the canvas. Reduced visual effects limit animated
particles and lighting for less capable devices.

Choose an unlocked campaign, mission, and torpedo type before beginning.
Select **Fleet Archive** on the patrol menu to browse every era, including
locked missions, illustrated player submarines, opposing classes, and
historical sources. The original, stylized submarine profiles reflect each
class's distinctive features; they are not scale technical drawings.
Each mission assigns a period-appropriate vessel; replaying an earlier mission
uses that mission's vessel.
Standard torpedoes are fast and reload quickly; heavy torpedoes are slower
but deal more damage. Use Q or **SONAR** to reveal mines, E or **DECOY**
to divert depth charges, and F or the ability button to use your era's
special ability. Sonar and abilities have cooldowns; decoys are limited.

* **Arctic convoy escort:** protect the convoy until it reaches safety.
* **Coastal mine clearance:** reveal and destroy a field of mines.
* **Deep-ocean hunt:** defeat a hostile fleet, including a boss submarine.
* **Volcanic trench salvage:** recover research capsules while surviving
  the deep.

Each era revisits these four mission types with its own story and escalating
objectives. Enemy patrols, surface searchlights, and boss submarines increase
the challenge. Settings provide volume, reduced visual effects, and optional
haptic feedback. The fullscreen button also requests landscape orientation
when supported by the device.

## Campaign and refits

Complete each era's four missions in order to unlock the next generation:

* **World War II — Elias Morgan:** Silent Running halves movement
  speed and prevents new surface depth-charge drops for six seconds. Existing
  charges and boss attacks remain dangerous.
* **Cold War — Daniel Morgan:** Burst Speed increases movement
  speed for four seconds.
* **Modern — Maya Morgan:** Towed Array reveals mines and marks
  hard-to-see hunters for eight seconds. Revealed mines can be destroyed.
* **Post-modern — Avery Morgan:** Drone Decoy distracts depth
  charges for up to eight seconds. Movement controls steer the drone while
  the submarine holds position; a charge destroys the drone on contact. In the
  final mission, the fictional **SSN 989 Abyssal** replaces the drone with
  Quantum Pulse: an expanding wave that destroys depth charges and damages each
  hostile it reaches once.

The fleet progresses with the mission timeline:

| Campaign | Player vessels in order | Opposing submarines in order |
| --- | --- | --- |
| WWII | Sargo, Gato, Balao, Tench | Type VIIB, VIIC, VIIC/41, VIIC/41; rare Type XXI boss |
| Cold War | Tench, Nautilus, Sturgeon, Los Angeles | Soviet S class, Whiskey, Victor I, Victor III |
| Modern | Seawolf, Virginia, Virginia Block III, Virginia Block IV | Akula I, Improved Akula, Yasen, Yasen-M |
| Post-modern | Orca flights I–III, SSN 989 Abyssal | Fictional Wraith I–IV and autonomous drones |

Historical entries are based on classes in service by each mission's year,
not on documented matchups. The U.S. entered WWII in December 1941 and its
submarines primarily fought in the Pacific; the 1939 opening and Atlantic
combat against U-boats are alternate history. Type XXI patrols were rare and
occurred only at the end of the war. The future fleet is entirely fictional.
The game's movement, durability, and weapons are arcade approximations, not
historical specifications. Historical references are linked in the archive.

Each commander starts as an ensign and earns a promotion for each distinct
mission completed, up to commander. The family service record preserves their
individual ranks and fictional medals: Patrol Commendation for a victory,
Untouched Hull for a victory without damage, Convoy Guardian for an intact
convoy, Flagship Hunter for sinking a boss on a successful patrol, and
Recovery Medal for completing a salvage mission. Replaying a mission cannot
earn another promotion or duplicate a medal. A failed patrol grants neither.

Successful patrols award credits; all patrols add a local score entry. Spend
credits between patrols on hull plating, sonar arrays, or torpedo tubes.
Achievements track campaign milestones and combat feats. At five and twelve
hostile defeats within a patrol, the hull is repaired by 30 points.

Records, credits, upgrades, achievements, and scores are stored locally and
do not synchronize across devices. Clearing browser storage resets them.
Existing saves retain their progress; previously completed missions count
toward the World War II campaign. Previously unlocked vessels remain recorded,
but each mission now assigns its timeline's vessel rather than allowing a
different starting vessel.

### Install on Android

Host the game over HTTPS, open it in Chrome on your Android device, then tap
**Install App** if offered or select **Install app** / **Add to Home screen**
from Chrome's menu. Launch SSN 989 from your home screen for a standalone
experience. After the first visit, the game shell is cached for offline play.

Run the focused game-rule tests with `npm test` (Node.js required).