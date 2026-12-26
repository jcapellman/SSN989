# SSN 989: Silent Running

A side-scrolling submarine arcade game. Sink enemy submarines, avoid depth
charges and collisions, complete missions, and unlock faster, more capable
submarines as your patrol progresses. Advancing to a new era also repairs
some hull damage.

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
shafts, parallax terrain, and blast shockwaves are rendered in the canvas.

Choose a mission, an unlocked starting vessel, and a torpedo type before
beginning. Standard torpedoes are fast and reload quickly; heavy torpedoes
are slower but deal more damage. Use Q or **SONAR** to reveal mines and E
or **DECOY** to divert depth charges. Sonar has a cooldown and each patrol
has a limited supply of decoys.

* **Arctic convoy escort:** protect the convoy until it reaches safety.
* **Coastal mine clearance:** reveal and destroy eight mines.
* **Deep-ocean hunt:** sink 15 hostiles, including a boss submarine.
* **Volcanic trench salvage:** recover salvage from the thermal vents while
  surviving the deep.

Enemy patrols, surface searchlights, and boss submarines increase the
challenge. Your best score and unlocked vessels are stored locally on the
device; clearing browser storage will reset them. Settings provide volume,
reduced visual effects, and optional haptic feedback. The fullscreen button
also requests landscape orientation when supported by the device.

## Campaign and refits

Follow the campaign map to unlock the next mission. Successful patrols award
credits and add a score entry to the local leaderboard. Spend credits between
patrols on hull plating, sonar arrays, or torpedo tubes. Achievements track
campaign milestones and combat feats. Campaign records are stored on this
device in the browser; they do not synchronize across devices.

### Install on Android

Host the game over HTTPS, open it in Chrome on your Android device, then tap
**Install App** if offered or select **Install app** / **Add to Home screen**
from Chrome's menu. Launch SSN 989 from your home screen for a standalone
experience. After the first visit, the game shell is cached for offline play.

Sink 5 enemies in a patrol to unlock the Skipjack class and 12 to unlock
the Seawolf class. Each submarine has improved speed and torpedo reload time.
Unlocked vessels remain available for future patrols.

Run the focused game-rule tests with `npm test` (Node.js required).