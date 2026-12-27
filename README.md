# SSN 989: Silent Running

A side-scrolling 3D submarine arcade game following four generations of the
Morgan family from World War II into the near future. It is built with
Godot 4.4.1 in [`godot/`](godot/) and targets desktop and Android. The earlier
browser version has been removed; the Godot game is the only version.

Open `godot/project.godot` in Godot and run the project, or run
`godot --path godot` after importing the project.

## Controls

The game supports both landscape orientations on Android, not portrait.
On desktop, use WASD or the arrow keys to steer and change depth, Space to
fire, Q for sonar, F for your era's special ability, E for a decoy, T to swap
between standard and heavy torpedoes, and P to pause. On a touchscreen, drag on
the left to steer and hold FIRE on the right; use the onscreen buttons for the
other actions. WWII torpedoes travel straight ahead: match a target's depth
before firing.

Standard torpedoes reload quickly; heavy torpedoes are slower, deal three
damage, and reload 2.4 times slower. The patrol carries 24 torpedoes, and the HUD
shows ammunition and reload status. Sonar labels enemies and reveals mines for
seven seconds, then needs a cooldown. Decoys (three per patrol) divert depth
charges. Sinking your fifth and twelfth hostile each repairs 30 hull points.

## Campaign

Four eras, each with four missions, unlock in order. Complete a campaign's
fourth mission to hand the family log to the next commander.

* **Arctic convoy escort:** stop enemy boats before three pass the convoy and
  survive until the timer ends.
* **Coastal mine clearance:** reveal mines with sonar and destroy them with
  torpedoes. A mine touching your hull costs 30 hull; one that slips past costs a
  convoy ship.
* **Deep-ocean hunt:** sink a hostile fleet and its tougher flagship.
* **Volcanic trench salvage:** recover glowing research capsules.

Each later mission assigns a newer vessel and faster opponents. The menu's
CAMPAIGN screen lists every mission; ARCHIVE lists every vessel; REFIT spends
credits; RECORD shows ranks, medals, achievements, and high scores.

Each era has its own special ability:

* **World War II — Elias Morgan:** Silent Running halves speed and prevents new
  depth charges for six seconds.
* **Cold War — Daniel Morgan:** Burst Speed raises speed for four seconds.
* **Modern — Maya Morgan:** Towed Array reveals mines and marks hostiles for
  eight seconds.
* **Post-modern — Avery Morgan:** Drone Decoy steers a drone that draws off a
  depth charge while the submarine holds position (up to eight seconds). In the
  final mission, the fictional **SSN 989 Abyssal** uses Quantum Pulse instead: an
  expanding wave that destroys depth charges and damages each hostile once.

Each commander has their own promotion ladder, earned one rank per distinct
mission completed (WWII: Ensign to Commander; Cold War: Lieutenant to Rear
Admiral; Modern: Lieutenant Commander to Vice Admiral; Post-modern: Commander to
Admiral). Starting a campaign's first mission plays a short skippable intro
cutscene (once per session); completing its fourth mission plays an outro.

Fictional medals are awarded once per campaign: Patrol Commendation for a victory,
Untouched Hull for a victory without damage, Convoy Guardian for an intact
convoy, Flagship Hunter for sinking a boss, and Recovery Medal for completing
a salvage mission. Replaying a mission earns no further promotion or duplicate
medal. A failed patrol grants neither.

Successful patrols award credits (100 plus a tenth of the score). Spend them on
hull plating (less damage), sonar arrays (faster cooldown), or torpedo tubes
(more damage), each up to level three, at 100, 200, then 300 credits. Achievements
track milestones and the ten best patrol scores are kept.

Progress, credits, refits, medals, achievements, scores, and settings are
saved locally in `user://ssn989-native.cfg` and do not sync across devices.
Uninstalling on Android removes them.

The fleet progresses with the mission timeline:

| Campaign | Player vessels in order | Opposing submarines in order |
| --- | --- | --- |
| WWII | Sargo, Gato, Balao, Tench | Type VIIB, VIIC, VIIC/41, VIIC/41; rare Type XXI boss |
| Cold War | Tench, Nautilus, Sturgeon, Los Angeles | Soviet S class, Whiskey, Victor I, Victor III |
| Modern | Seawolf, Virginia, Virginia Block III, Virginia Block IV | Akula I, Improved Akula, Yasen, Yasen-M |
| Post-modern | Orca flights I–III, SSN 989 Abyssal | Fictional Wraith I–IV |

Historical entries are based on classes in service by each mission's year,
not on documented matchups. The U.S. entered WWII in December 1941 and its
submarines primarily fought in the Pacific; the 1939 opening and Atlantic
combat against U-boats are alternate history. Type XXI patrols were rare and
occurred only at the end of the war. The future fleet is entirely fictional.
The game's movement, durability, and weapons are arcade approximations, not
historical specifications. Historical references are linked in the archive.

Campaign, rank, cutscene, ability, and vessel data live in
`godot/data/fleet.json`; edit that file directly.

## Presentation

Class-specific 3D models use approximate length/beam ratios, shaped hull
sections, deck guns, railings, flood vents, masts, dive planes, missile hatches,
propellers, and pump-jet shrouds. The archive rotates each model for inspection.
Equipment reflects representative service-era fits, not exact blueprints or
every boat's refit. Future craft are deliberately fictional.

Every submarine has animated screws or pump-jet rotors and rising bubble wakes.
Weapon hits and collisions produce a brief explosion on the player's hull.
Destroyed boats produce an animated explosion and break into their actual hull and
fitting meshes; these are bounded visual effects, not a physics simulation.
The scrolling seabed has layered sediment, rippled sand, rock shelves, pebbles,
kelp, and wreck fragments, lit by moving caustics, sunbeams, and suspended
particles under a moonlit sky.

Sinking a boat in a WWII patrol reveals your last position to the Luftwaffe: a
three-second warning precedes a bomber pass dropping three bombs around that
location. This mechanic belongs to the game's alternate-history scenario, not a
claim about real 1939 operations.

Surface escorts include an M1935 minesweeper in the WWII patrol; the archive
also previews a 1970s Krivak I frigate, an Udaloy I destroyer, and a fictional
future escort. Depth charges launch from the escort's stern and detonate on
contact with the player or seabed; their timing is an arcade abstraction. WWII
speeds use a compressed arcade scale. Movement, range, reloads, and scenery are
not a simulator.

Settings control synthesized music, sound effects, and optional Android haptic
feedback.

## Android

Install Godot 4.4.1 export templates, OpenJDK 17, and the Android SDK as
described in the [Godot Android export guide](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_android.html).
Configure the editor's Java and Android SDK paths, then export the included
`Android` preset as a debug APK. Google Play distribution requires additional
release signing, current target API compliance, and an Android App Bundle.
Android export and physical-device performance have not yet been verified.

### Build a test APK with GitHub Actions

The [Android test APK workflow](.github/workflows/android-apk.yml) builds the game
on pushes and pull requests that change it. Once the workflow is on the default
branch, you can also open **Actions > Android test APK > Run workflow** and choose
a branch. It installs Godot 4.4.1, Android SDK tools, and Java 17, runs the smoke
tests, and verifies the APK's debug signature. No repository secrets are required.

Open a successful run, download **ssn989-android-debug-\<run number\>** under
**Artifacts**, and extract the ZIP. Transfer `ssn989-debug.apk` to your Android
device, open it, and allow installation from that source when prompted.
Alternatively, install over USB with `adb install ssn989-debug.apk`. Artifacts
expire after 14 days and include a SHA-256 checksum.

The APK supports ARM64 devices and x86_64 emulators, not older 32-bit-only phones.
Each run generates a new debug signing key: uninstall an earlier build before
installing a new one if Android reports a signature conflict. These are test
builds, not Play Store releases; successful export does not establish device
performance or rendering quality.

## Tests

```sh
godot --headless --path godot --import
godot --headless --path godot --script res://tests/smoke.gd
```
