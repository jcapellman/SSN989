# SSN 989: Silent Running

A side-scrolling submarine arcade game. Sink enemy submarines, avoid depth
charges and collisions, and unlock faster, more capable submarines as your
patrol progresses. Advancing to a new era also repairs some hull damage.

## Play

Serve this directory over HTTP, for example:

```sh
python3 -m http.server 8000
```

The game uses original Web Audio synthesis for its low underwater music bed,
sonar pings, torpedo launches, hull hits, and explosions. Press **SOUND ON**
to mute or restore audio. Sound starts after you begin a patrol to comply with
mobile browser audio policies.

Open <http://localhost:8000>. Move with WASD or the arrow keys, hold Space
to fire, and press P or use the pause button to pause and resume. Touch
controls are overlaid on the game for touch devices. Your patrol ends when
your hull integrity reaches zero. Surface caustics, drifting silt, light
shafts, parallax terrain, and blast shockwaves are rendered in the canvas.

### Install on Android

Host the game over HTTPS, open it in Chrome on your Android device, then tap
**Install App** if offered or select **Install app** / **Add to Home screen**
from Chrome's menu. Launch SSN 989 from your home screen for a standalone
experience. After the first visit, the game shell is cached for offline play.

Sink 5 enemies to unlock the Skipjack class and 12 to unlock the Seawolf
class. Each submarine has improved speed and torpedo reload time.

Run the focused game-rule tests with `npm test` (Node.js required).