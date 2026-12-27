"""Surface ships (Y = 0 at the waterline) and the bomber, in metres from bow or nose."""
import math

import numpy as np

from geometry import Builder, Hull, outline, pchip, skin

SHIP_LENGTH = 13.0
BOMBER_LENGTH = 3.5

KRIEGSMARINE = {"hull": "#8d9a9b", "steel": "#9aa6a5", "dark": "#30393c", "light": "#c0c8c2", "deck": "#6a5f4c", "antifoul": "#5a2a23", "glass": "#4f6a72", "boat": "#b9b7a4"}
SOVIET_SHIP = {"hull": "#7b8b90", "steel": "#8a999c", "dark": "#2d383c", "light": "#b4bebd", "deck": "#6d3f34", "antifoul": "#5f2c26", "glass": "#3f5a64", "boat": "#c98a4a", "pad": "#4d5a55", "bronze": "#96834f"}
FUTURE_SHIP = {"hull": "#5b6d76", "steel": "#687b84", "dark": "#222d34", "light": "#97a9ae", "deck": "#3f4d54", "antifoul": "#3a2230", "glass": "#2d4a58", "pad": "#3b5753", "glow": ("#bd72ff", "#bd72ff")}
LUFTWAFFE = {"top": "#4b5748", "belly": "#8fa9b2", "dark": "#23292a", "light": "#8b9289", "glass": "#a9ccd0", "white": "#d9dcd4", "yellow": "#c9a63c"}


def ship_hull(b, rows, bulge=2.6):
    """Rows: station, deck half-width, waterline half-width, deck height, keel depth."""
    rows = np.array(rows, float)
    s = np.unique(np.concatenate([np.linspace(0, b.length, b.pick(48, 170)), rows[:, 0]]))
    deck, water, top, keel = (pchip(rows[:, 0], rows[:, i], s) for i in range(1, 5))
    steps = b.pick(5, 12)
    t = np.linspace(0, 1, steps)
    # Flare is concave: the sides stay fine near the waterline and open at the deck.
    above = [np.stack([water + (deck - water) * q ** 1.6, top * q, s], 1) for q in t]
    ring = np.stack(above + [p * [-1, 1, 1] for p in reversed(above)], 1)
    v, f = skin(ring)
    around = np.concatenate([np.tile(np.arange(ring.shape[1] + 1) / ring.shape[1], len(s)), np.full(2 * (ring.shape[1] + 2), 0.5)])
    b.add(v, f, "hull", "HullSectionSurface", np.stack([around, v[:, 2] / b.length], 1), 32)
    below = [np.stack([water * (1 - q ** bulge) ** (1 / bulge), keel * q, s], 1) for q in np.linspace(0, 0.9999, b.pick(8, 18))]
    v, f = skin(np.stack(below + [p * [-1, 1, 1] for p in reversed(below)], 1))
    b.add(v, f, "antifoul", crease=45)
    inner = np.maximum(deck - 0.18, 0.02)
    v, f = skin(np.stack([np.stack([x * inner, top + y, s], 1) for x, y in ((1, -0.1), (1, 0.05), (-1, 0.05), (-1, -0.1))], 1))
    b.add(v, f, "deck", crease=30)
    return lambda z: float(pchip(rows[:, 0], rows[:, 3], z)), lambda z: float(pchip(rows[:, 0], rows[:, 1], z))


def house(b, size, at, material="steel", front=0.0, back=0.0, side=0.0):
    """Superstructure block with raked faces; `at` is the centre of its base."""
    w, h, l = size
    x, y, z = at
    w /= 2
    rings = [[(-w, z - l / 2), (w, z - l / 2), (w, z + l / 2), (-w, z + l / 2)],
             [(-w + side, z - l / 2 + front), (w - side, z - l / 2 + front), (w - side, z + l / 2 - back), (-w + side, z + l / 2 - back)]]
    v, f = skin(np.array([[(px + x, y + h * i, pz) for px, pz in ring] for i, ring in enumerate(rings)]))
    b.add(v, f, material, crease=20)


def window_band(b, half, y, z, front, count, size=(0.55, 0.55)):
    """Bridge windows across the front and along both wings."""
    for x in np.linspace(-half * 0.85, half * 0.85, count):
        b.box((half * 1.4 / count, size[1], 0.08), (x, y, z - 0.02), "glass", pitch=-front)
    for i in range(b.pick(2, 4)):
        b.pair((0.08, size[1], size[0]), (half + 0.02, y, z + 0.9 + i * 1.1), "glass")


def scuttles(b, half, y, start, end):
    for z in np.arange(start, end, b.pick(3.6, 1.8)):
        b.lathe([(-0.05, 0.2), (0.05, 0.2)], (half(z), y, z), "x", "dark", sides=b.pick(6, 12))
        b.lathe([(-0.05, 0.2), (0.05, 0.2)], (-half(z), y, z), "x", "dark", sides=b.pick(6, 12))


def funnel(b, at, size, height, rake=0.0, cap=0.9, material="steel"):
    x, y, z = at
    w, l = size
    n = b.pick(20, 44)
    t = math.tau * np.arange(n) / n
    loop = lambda yy, k, dz: np.stack([x + np.cos(t) * w / 2 * k, np.full(n, yy), z + dz + np.sin(t) * l / 2 * k], 1)
    v, f = skin(np.array([loop(y, 1.05, 0), loop(y + height - cap, 1, rake * 0.8)]))
    b.add(v, f, material)
    v, f = skin(np.array([loop(y + height - cap, 1.04, rake * 0.8), loop(y + height, 1.04, rake), loop(y + height, 0.85, rake), loop(y + height - 0.3, 0.8, rake)]))
    b.add(v, f, "dark")


def lattice(b, z, base, top, foot, head, material="light", tiers=5):
    """Four-legged lattice mast, with struts thickened to stay visible at game scale."""
    level = lambda t: [((foot + (head - foot) * t) * sx, base + (top - base) * t, z + (foot + (head - foot) * t) * sz) for sx, sz in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
    for i in range(4):
        b.tube(level(0)[i], level(1)[i], 0.2, material, end=0.15)
    for tier in range(tiers):
        lower, upper = level(tier / tiers), level((tier + 1) / tiers)
        for i in range(4):
            b.tube(upper[i], upper[(i + 1) % 4], 0.12, material, sides=5)
            b.tube(lower[i], upper[(i + 1) % 4], 0.12, material, sides=5)


def lifeboat(b, at, length=6.0, material="boat"):
    x, y, z = at
    for side in (1, -1):
        hull = Hull([(z - length / 2, 0.05, 0.4, 0.0, 0.3), (z - length * 0.3, length * 0.13, 0.35, -0.5, 0.25), (z + length * 0.25, length * 0.14, 0.35, -0.55, 0.25), (z + length / 2, 0.08, 0.4, -0.1, 0.3)], offset=0)
        ring = hull.rings(np.linspace(z - length / 2, z + length / 2, b.pick(9, 22)), b.pick(12, 26)) + [side * x, y, 0]
        v, f = skin(ring)
        b.add(v, f, material)
        for dz in (-length * 0.33, length * 0.33):
            b.wire([(side * (x - 0.9), y - 1.1, z + dz), (side * (x - 0.85), y + 0.9, z + dz), (side * x, y + 1.4, z + dz), (side * (x + 0.2), y + 0.4, z + dz)], 0.08, "light")


def naval_gun(b, z, deck, turret, barrels, length, bore, forward=True, shield=False):
    """Enclosed mount, or an open-backed splinter shield for wartime single guns."""
    way = -1 if forward else 1
    w, h, l = turret
    b.lathe([(-0.4, w * 0.42), (0.35, w * 0.42)], (0, deck, z), "y", "dark")
    front, back = (h * 0.42, h * 0.12) if forward else (h * 0.12, h * 0.42)
    house(b, (w, h, l), (0, deck + 0.3, z), "steel", front, back, w * 0.09)
    if shield:
        b.box((w * 0.7, h * 0.75, 0.06), (0, deck + 0.3 + h * 0.4, z - way * (l / 2 + 0.01)), "dark")
    for i in range(barrels):
        x = (i - (barrels - 1) / 2) * w * 0.36
        y = deck + 0.3 + h * 0.55
        b.tube((x, y, z + way * l * 0.4), (x, y + length * 0.1, z + way * (l * 0.4 + length)), bore * 1.7, "light", end=bore)
        b.tube((x, y, z + way * l * 0.38), (x, y + length * 0.03, z + way * (l * 0.4 + length * 0.28)), bore * 2.6, "dark", end=bore * 2.2)


def ship_screws(b, x, y, z, radius, blades):
    for side in (1, -1):
        b.tube((side * x * 0.8, y + 0.7, z - 11), (side * x, y, z), 0.18, "light")
        b.propeller((side * x, y, z), radius, blades, material="dark")
        b.fin((side * x, y + radius + 0.3, z + 1.0, 2.2, 0.14), (side * x, y - radius, z + 1.2, 1.7, 0.1), "antifoul")


def rail(b, half, deck, start, end, spacing=2.8):
    zs = np.linspace(start, end, b.pick(6, 14))
    b.railing([(half(z) - 0.2, deck(z), z) for z in zs], 1.05, "light", spacing)


def rbu(b, x, y, z):
    """Horseshoe of twelve anti-submarine rocket tubes."""
    b.lathe([(0, 0.55), (0.9, 0.4)], (x, y, z), "y", "steel")
    for i in range(b.pick(8, 12)):
        a = math.radians(-40 + 260 * i / (b.pick(8, 12) - 1))
        dx, dy = math.cos(a) * 0.75, math.sin(a) * 0.75
        b.tube((x + dx, y + 1.5 + dy, z + 0.8), (x + dx, y + 1.8 + dy, z - 1.1), 0.17, "dark", sides=b.pick(6, 12))


def minesweeper(name, high):
    length = 68.1
    b = Builder(name, length, SHIP_LENGTH, high, KRIEGSMARINE, turned=True)
    deck, half = ship_hull(b, [(0, 0.12, 0.03, 5.6, -0.1), (2.5, 1.15, 0.35, 5.35, -1.6), (8, 2.7, 1.8, 4.9, -2.3), (16, 3.9, 3.3, 4.5, -2.5), (25.6, 4.3, 4.1, 4.3, -2.6), (26, 4.35, 4.15, 2.3, -2.6),
                               (40, 4.35, 4.25, 2.1, -2.65), (54, 4.0, 3.7, 2.15, -2.4), (63, 3.1, 2.4, 2.35, -1.2), (67, 1.7, 0.9, 2.5, -0.3), (length, 0.6, 0.15, 2.55, -0.05)])
    scuttles(b, half, 3.2, 8, 25)
    scuttles(b, half, 1.2, 28, 60)
    # Single 10.5 cm guns on the forecastle and after deckhouse.
    naval_gun(b, 12.2, deck(12), (2.3, 1.8, 2.2), 1, 4.4, 0.09, True, True)
    house(b, (3.4, 2.1, 6.0), (0, 2.1, 52.5), "steel")
    naval_gun(b, 53.0, 4.2, (2.3, 1.8, 2.2), 1, 4.4, 0.09, False, True)
    # Bridge block, wheelhouse, open bridge, and pole foremast.
    house(b, (6.0, 2.3, 8.0), (0, 4.3, 21.5), "steel", 0.1)
    house(b, (4.8, 2.3, 5.0), (0, 6.6, 20.4), "steel", 0.35, 0.1, 0.1)
    window_band(b, 2.35, 7.9, 18.1, 8, b.pick(5, 7))
    b.box((7.4, 0.12, 2.4), (0, 8.9, 20.4), "steel")
    for side in (1, -1):
        b.box((0.08, 1.0, 2.4), (side * 3.7, 9.4, 20.4), "steel")
        b.box((1.3, 1.0, 0.08), (side * 3.05, 9.4, 19.2), "steel")
        b.lathe([(-0.35, 0.4), (0.3, 0.45)], (side * 3.0, 9.6, 21.2), "z", "light")
    b.box((4.6, 1.0, 0.08), (0, 9.4, 18.6), "steel")
    b.box((2.6, 0.35, 0.5), (0, 10.3, 20.2), "dark")
    b.tube((0, 8.8, 22.4), (0, 17.4, 23.3), 0.2, "steel", end=0.08)
    b.tube((0, 4.3, 24.6), (0, 14.0, 22.9), 0.12, "steel")
    b.box((4.6, 0.1, 0.1), (0, 14.4, 23.0), "steel")
    b.lathe([(0, 0.75), (0.9, 0.85)], (0, 12.4, 22.75), "y", "steel")
    # Single funnel on the long midships casing, boats abreast.
    house(b, (4.0, 2.3, 19.0), (0, 2.1, 36.5), "steel")
    funnel(b, (0, 4.4, 32.0), (2.2, 3.4), 6.2, 0.5)
    b.tube((0, 4.4, 30.0), (0, 10.0, 30.3), 0.16, "light")
    for z in (35.6, 39.0, 42.0):
        for side in (1, -1):
            b.lathe([(0, 0.24), (1.4, 0.24), (1.9, 0.42), (2.0, 0.42)], (side * 1.4, 4.3, z), "y", "steel", sides=b.pick(8, 16))
    lifeboat(b, (3.3, 4.6, 38.0), 6.4)
    b.tub(4.4, 5.5, 43.2, 46.4, 1.5, floor=4.6, nose=0.5, tail=0.5)
    b.tube((0, 4.6, 44.8), (0, 5.7, 44.8), 0.22, "light")
    for x in (-0.16, 0.16):
        b.tube((x, 5.9, 44.6), (x, 6.6, 46.9), 0.06, "dark")
    b.tube((0, 2.0, 48.4), (0, 13.6, 49.0), 0.16, "steel", end=0.07)
    b.tube((0, 5.2, 48.8), (0, 8.2, 56.2), 0.11, "steel")
    b.wire([(0, 17.2, 23.3), (0, 13.4, 49.0)], 0.03)
    # Sweep winch, paravanes, davits, and stern depth-charge racks.
    b.lathe([(-1.3, 0.9), (-1.2, 0.5), (1.2, 0.5), (1.3, 0.9)], (0, 3.2, 58.2), "x", "dark")
    for side in (1, -1):
        b.lathe([(-1.6, 0.05), (-1.0, 0.34), (0.8, 0.3), (1.6, 0.05)], (side * 2.5, 2.8, 60.0), "z", "boat", sides=b.pick(8, 16))
        b.fin((side * 1.8, 2.8, 59.5, 0.7, 0.04), (side * 3.2, 2.8, 59.7, 0.5, 0.03), "boat")
        b.wire([(side * 1.6, 2.4, 65.8), (side * 1.6, 4.6, 66.4), (side * 1.7, 4.8, 67.8)], 0.12, "light")
        for i in range(4):
            b.lathe([(-0.45, 0.3), (0.45, 0.3)], (side * 1.1, 2.95, 61.6 + i * 0.75), "x", "dark", sides=b.pick(8, 14))
        b.box((0.9, 0.08, 3.6), (side * 1.1, 2.6, 62.8), "light")
    for side in (1, -1):
        b.box((0.12, 0.8, 0.9), (side * (half(4) * 0.8), 3.9, 4.2), "dark")
    b.lathe([(0, 0.45), (0.6, 0.3), (0.8, 0.45)], (0, deck(6), 6.4), "y", "dark")
    b.tube((0, deck(1), 0.9), (0, deck(1) + 2.4, 0.6), 0.05, "light")
    rail(b, half, deck, 1.5, 25)
    rail(b, half, deck, 27, 66)
    ship_screws(b, 1.9, -1.7, 61.0, 1.0, 3)
    return b


def krivak(name, high):
    length = 123.5
    b = Builder(name, length, SHIP_LENGTH, high, SOVIET_SHIP, turned=True)
    deck, half = ship_hull(b, [(0, 0.15, 0.03, 9.2, -0.1), (5, 2.1, 0.6, 8.7, -2.8), (15, 4.6, 2.5, 7.8, -4.2), (30, 6.5, 5.0, 6.8, -4.5), (45, 7.0, 6.5, 6.1, -4.6), (75, 7.05, 6.8, 5.6, -4.6),
                               (102, 6.8, 6.4, 5.6, -4.0), (112.6, 6.4, 5.9, 5.6, -2.4), (113, 6.4, 5.9, 3.2, -2.3), (length, 5.7, 4.9, 3.3, -0.5)])
    b.pod((0, -5.4, 13), 15, 1.7, "antifoul")
    # The four-round Metel launcher on the bow: the class's "hot dog pack".
    house(b, (4.6, 1.2, 5.0), (0, deck(23), 23.5), "steel")
    for i in range(4):
        x = (i - 1.5) * 1.62
        b.box((1.5, 1.55, 9.2), (x, deck(23) + 2.0, 22.6), "steel", pitch=5)
        b.box((1.25, 1.3, 0.12), (x, deck(23) + 2.42, 17.95), "dark", pitch=5)
        b.box((1.25, 1.3, 0.12), (x, deck(23) + 1.58, 27.2), "dark", pitch=5)
    b.box((8.6, 1.1, 0.12), (0, deck(11) + 0.5, 11.5), "steel", pitch=25)
    # Osa-M launcher bins fore and aft, flush when stowed.
    for z, base in ((33.2, deck(33)), (88.0, 8.2)):
        b.lathe([(0, 1.6), (1.1, 1.6), (1.35, 1.2)], (0, base, z), "y", "light")
    for side in (1, -1):
        rbu(b, side * 2.6, deck(38) + 2.3, 38.4)
    house(b, (9.4, 2.4, 6.5), (0, deck(38), 39.0), "steel", 0.6)
    house(b, (11.2, 2.8, 15.0), (0, 6.1, 49.0), "steel", 0.5)
    house(b, (9.6, 2.7, 11.0), (0, 8.8, 48.0), "steel", 0.8, 0.2, 0.3)
    window_band(b, 4.6, 10.6, 43.05, 15, b.pick(7, 11), (0.7, 0.7))
    b.box((13.4, 0.14, 2.8), (0, 11.5, 45.6), "steel")
    house(b, (4.6, 2.6, 5.0), (0, 11.5, 48.4), "steel", 0.4, 0.3, 0.3)
    b.lathe([(0, 0.8), (0.7, 1.1), (1.5, 0.8), (1.8, 0)], (0, 14.1, 46.9), "y", "light")
    for x in (-1.3, 1.3):
        b.lathe([(-0.5, 0.2), (0, 1.25), (0.15, 1.25)], (x, 14.6, 49.6), "z", "light")
    # Lattice mast with the paired Head Net antennas.
    lattice(b, 54.6, 8.8, 20.0, 1.7, 0.7)
    b.box((2.4, 0.2, 2.4), (0, 20.0, 54.6), "steel")
    for way in (-1, 1):
        b.box((6.2, 1.7, 0.18), (0, 21.3, 54.6 + way * 0.8), "light", pitch=way * 16)
        if high:
            for i in range(9):
                b.box((0.06, 1.8, 0.3), (-2.8 + i * 0.7, 21.3, 54.6 + way * 0.8), "dark", pitch=way * 16)
    b.tube((0, 20.0, 55.8), (0, 25.0, 56.2), 0.1, "light", end=0.04)
    b.box((5.6, 0.12, 0.12), (0, 17.4, 54.6), "light")
    # Midships: torpedo tubes, boats, and the single squat funnel.
    house(b, (6.8, 2.5, 34.0), (0, 5.6, 73.0), "steel")
    for side in (1, -1):
        for i in range(4):
            b.tube((side * (4.4 + i * 0.6), 6.7, 60.0), (side * (4.5 + i * 0.68), 6.7, 67.6), 0.29, "light", sides=b.pick(8, 18))
        b.lathe([(0, 0.9), (0.7, 0.8)], (side * 5.3, 5.6, 63.8), "y", "dark")
    lifeboat(b, (5.6, 8.0, 73.0), 7.0)
    house(b, (6.2, 5.0, 9.0), (0, 8.1, 77.0), "steel", 0.8, 0.5, 0.5)
    house(b, (5.0, 0.9, 6.8), (0, 13.0, 77.2), "dark", 0.2, 0.2, 0.2)
    b.tube((0, 8.1, 70.2), (0, 16.5, 70.2), 0.18, "light", end=0.08)
    house(b, (6.6, 2.6, 13.0), (0, 5.6, 92.0), "steel")
    b.lathe([(0, 0.9), (0.9, 1.0), (1.6, 0.9), (2.0, 0)], (0, 8.1, 84.6), "y", "light")
    b.lathe([(-0.5, 0.2), (0, 1.3), (0.15, 1.3)], (0, 10.4, 83.6), "z", "light")
    # Two twin 76 mm mounts trained aft.
    naval_gun(b, 95.4, 8.2, (4.0, 2.2, 4.6), 2, 4.4, 0.08, False)
    naval_gun(b, 106.0, 5.6, (4.0, 2.2, 4.6), 2, 4.4, 0.08, False)
    house(b, (7.4, 1.6, 6.5), (0, 3.2, 117.2), "steel", 0.4, 0.4, 0.3)
    b.box((2.6, 1.3, 0.12), (0, 2.0, 123.5), "dark")
    scuttles(b, half, 4.2, 26, 108)
    if high:
        scuttles(b, half, 2.3, 34, 104)
    b.lathe([(0, 0.55), (0.8, 0.4), (1.0, 0.55)], (0, deck(7), 7.5), "y", "dark")
    for side in (1, -1):
        b.box((0.14, 1.2, 1.3), (side * 1.75, 6.9, 5.4), "dark")
    b.tube((0, deck(1), 1.0), (0, deck(1) + 3.0, 0.7), 0.06, "light")
    b.tube((0, 3.3, 122.6), (0, 6.8, 123.3), 0.06, "light")
    rail(b, half, deck, 2, 110)
    rail(b, half, deck, 114, 123)
    ship_screws(b, 3.6, -3.6, 111, 1.7, 4)
    return b


def udaloy(name, high):
    length = 163.0
    b = Builder(name, length, SHIP_LENGTH, high, SOVIET_SHIP, turned=True)
    deck, half = ship_hull(b, [(0, 0.2, 0.03, 12.4, -0.1), (7, 3.0, 0.8, 11.6, -3.6), (20, 6.2, 3.2, 10.2, -5.8), (40, 8.8, 6.6, 8.8, -6.1), (60, 9.55, 8.6, 8.0, -6.2), (100, 9.65, 9.2, 7.3, -6.2),
                               (135, 9.2, 8.4, 7.3, -4.8), (157, 8.2, 7.2, 7.3, -1.6), (157.4, 8.2, 7.2, 4.0, -1.5), (length, 7.9, 6.7, 4.0, -0.5)])
    b.pod((0, -7.2, 17), 22, 2.3, "antifoul")
    # Kinzhal launcher lids ahead of two superfiring 100 mm guns.
    for x, z in ((-1.7, 15.5), (1.7, 15.5), (-1.7, 19.3), (1.7, 19.3)):
        b.lathe([(0, 1.5), (0.35, 1.5), (0.45, 1.25)], (x, deck(z), z), "y", "light")
    naval_gun(b, 28.0, deck(28), (4.4, 2.9, 5.6), 1, 5.4, 0.12)
    house(b, (6.4, 2.8, 8.4), (0, deck(37), 38.6), "steel", 0.4)
    naval_gun(b, 37.6, deck(37) + 2.8, (4.4, 2.9, 5.6), 1, 5.4, 0.12)
    # Forward superstructure with stepped bridge.
    house(b, (12.6, 3.2, 24.0), (0, 8.2, 57.0), "steel", 0.8)
    house(b, (12.0, 3.0, 19.0), (0, 11.4, 57.0), "steel", 0.8, 0.3, 0.3)
    house(b, (11.4, 3.0, 14.0), (0, 14.4, 55.6), "steel", 1.0, 0.4, 0.4)
    window_band(b, 5.5, 16.2, 49.15, 17, b.pick(9, 13), (0.8, 0.8))
    b.box((17.4, 0.16, 3.4), (0, 14.45, 51.6), "steel")
    house(b, (6.0, 3.0, 7.0), (0, 17.4, 56.0), "steel", 0.8, 0.6, 0.5)
    b.lathe([(0, 1.1), (0.8, 1.5), (2.2, 1.2), (2.8, 0)], (0, 20.2, 54.6), "y", "light")
    # Quad Rastrub launchers angled up beneath each bridge wing.
    for side in (1, -1):
        for i in range(2):
            for j in range(2):
                b.box((1.55, 1.6, 9.6), (side * (7.0 + i * 1.65), 10.3 + j * 1.7, 50.6), "steel", pitch=14)
                b.box((1.25, 1.3, 0.14), (side * (7.0 + i * 1.65), 11.48 + j * 1.7, 45.92), "dark", pitch=14)
    # Foremast and the taller main radar mast.
    lattice(b, 61.0, 17.4, 26.0, 1.6, 0.6)
    b.box((5.0, 2.0, 0.25), (0, 26.9, 61.0), "light", pitch=-12)
    house(b, (6.0, 6.5, 6.0), (0, 11.0, 74.5), "steel", 1.0, 1.0, 1.0)
    lattice(b, 74.5, 17.4, 28.6, 2.0, 0.7)
    for way in (-1, 1):
        b.box((7.6, 2.6, 0.25), (0, 30.2, 74.5 + way * 0.8), "light", pitch=way * 14)
    b.tube((0, 28.6, 76.0), (0, 34.0, 76.3), 0.12, "light", end=0.05)
    for y in (22.0, 25.5):
        b.box((7.0, 0.14, 0.14), (0, y, 74.5), "light")
    # Two pairs of side-by-side funnels.
    house(b, (12.0, 3.4, 44.0), (0, 7.6, 89.0), "steel", 0.3, 0.3)
    for z in (81.5, 102.0):
        house(b, (9.6, 2.2, 8.0), (0, 11.0, z), "steel", 0.4, 0.4, 0.3)
        for x in (-2.5, 2.5):
            house(b, (3.6, 5.4, 6.4), (x, 12.8, z), "steel", 0.5, 0.2, 0.25)
            house(b, (3.2, 1.0, 5.6), (x, 18.2, z + 0.1), "dark", 0.2, 0.1, 0.1)
    for side in (1, -1):
        for i in range(4):
            b.tube((side * (6.9 + (i % 2) * 0.75), 8.4 + (i // 2) * 0.75, 86.0), (side * (6.9 + (i % 2) * 0.75), 8.4 + (i // 2) * 0.75, 94.0), 0.32, "light", sides=b.pick(8, 18))
        for z in (107.5, 112.0):
            b.lathe([(0, 0.9), (1.2, 0.9), (1.8, 0.6), (2.0, 0)], (side * 6.8, 8.6, z), "y", "light")
            b.tube((side * 6.8, 9.9, z), (side * 8.6, 10.5, z), 0.16, "dark")
        rbu(b, side * 4.6, 14.4, 118.0)
    lifeboat(b, (7.6, 11.0, 98.5), 8.0)
    b.tube((0, 11.0, 91.5), (0, 16.5, 91.5), 0.5, "light")
    b.tube((0, 16.2, 91.5), (0, 14.4, 97.5), 0.26, "boat")
    # Aft Kinzhal lids, director, and twin helicopter hangars.
    for x in (-1.9, 1.9):
        b.lathe([(0, 1.5), (0.4, 1.5), (0.5, 1.25)], (x, 11.0, 109.5), "y", "light")
    house(b, (15.6, 3.6, 13.0), (0, 7.2, 116.9), "steel")
    house(b, (6.0, 3.6, 9.0), (0, 10.9, 118.0), "steel", 0.5, 0.5, 0.4)
    b.lathe([(0, 1.0), (0.8, 1.4), (2.0, 1.1), (2.6, 0)], (0, 14.4, 116.0), "y", "light")
    for side in (1, -1):
        house(b, (7.2, 5.6, 16.0), (side * 4.1, 7.2, 130.8), "steel", 0.6, 0.2, 0.15)
        b.box((5.6, 4.6, 0.12), (side * 4.1, 9.8, 138.75), "dark")
        if high:
            for i in range(6):
                b.box((5.6, 0.07, 0.16), (side * 4.1, 7.9 + i * 0.75, 138.8), "light")
    b.box((1.6, 4.4, 15.6), (0, 9.4, 130.8), "steel")
    b.box((14.6, 0.14, 16.0), (0, 7.42, 148.2), "pad")
    ring = [(math.sin(a) * 4.6, 7.52, 148.2 + math.cos(a) * 4.6) for a in np.linspace(0, math.tau, b.pick(17, 41))]
    b.wire(ring, 0.12, "light")
    b.box((0.3, 0.05, 4.2), (-1.0, 7.52, 148.2), "light")
    b.box((0.3, 0.05, 4.2), (1.0, 7.52, 148.2), "light")
    b.box((2.0, 0.05, 0.3), (0, 7.52, 148.2), "light")
    b.box((6.0, 2.6, 0.14), (0, 2.6, 163.0), "dark")
    scuttles(b, half, 5.6, 36, 150)
    if high:
        scuttles(b, half, 3.4, 44, 146)
    b.lathe([(0, 0.7), (1.0, 0.5), (1.2, 0.7)], (0, deck(9), 9.5), "y", "dark")
    for side in (1, -1):
        b.box((0.16, 1.5, 1.6), (side * 2.3, 9.3, 7.2), "dark")
    b.tube((0, deck(1), 1.2), (0, deck(1) + 3.6, 0.9), 0.07, "light")
    rail(b, half, deck, 2, 156, 3.4)
    ship_screws(b, 4.6, -4.8, 146, 2.2, 5)
    return b


def wraith_escort(name, high):
    length = 150.0
    b = Builder(name, length, SHIP_LENGTH, high, FUTURE_SHIP, turned=True)
    # Fictional: tumblehome hull with a wave-piercing bow that rakes aft.
    deck, half = ship_hull(b, [(0, 0.05, 0.12, 3.6, -1.5), (8, 0.9, 1.9, 5.4, -4.2), (22, 3.4, 4.9, 6.6, -5.2), (45, 6.6, 8.1, 7.0, -5.6), (75, 7.8, 9.5, 7.0, -5.8), (115, 7.6, 9.3, 6.8, -4.8), (length, 6.6, 7.8, 6.6, -1.2)])
    house(b, (12.6, 5.4, 50.0), (0, 6.8, 71.0), "steel", 6.0, 3.0, 1.7)
    house(b, (8.8, 5.0, 26.0), (0, 12.2, 68.0), "steel", 4.2, 3.4, 1.4)
    house(b, (5.6, 4.6, 12.0), (0, 17.2, 67.4), "steel", 2.4, 2.4, 1.1)
    for x in np.linspace(-2.9, 2.9, b.pick(5, 9)):
        b.box((5.2 / b.pick(5, 9), 0.9, 0.1), (x, 15.4, 57.55), "glass", pitch=-40)
    for i in range(b.pick(4, 9)):
        b.pair((0.1, 0.8, 1.2), (3.55, 15.2, 60.2 + i * 1.7), "glass", roll=-15)
    b.tube((0, 21.8, 67.4), (0, 27.0, 67.4), 0.7, "steel", end=0.25)
    b.pair((0.12, 2.6, 3.8), (2.35, 19.4, 67.4), "dark", roll=-13)
    b.box((3.0, 2.4, 0.14), (0, 19.3, 62.5), "dark", pitch=-27)
    house(b, (4.4, 2.4, 6.6), (0, deck(27), 27.0), "steel", 1.5, 1.0, 1.2)
    b.tube((0, deck(27) + 1.5, 24.8), (0, deck(27) + 2.2, 18.6), 0.22, "light", end=0.13)
    for row in range(b.pick(4, 6)):
        for x in (-1.5, 0, 1.5):
            b.box((1.2, 0.16, 1.2), (x, deck(37) + 0.12, 34.5 + row * 1.6), "light")
            b.box((0.9, 0.2, 0.9), (x, deck(37) + 0.14, 34.5 + row * 1.6), "dark")
    house(b, (12.4, 5.2, 20.0), (0, 6.7, 107.0), "steel", 1.0, 0.6, 1.6)
    b.box((8.0, 4.2, 0.14), (0, 9.0, 116.7), "dark", pitch=6)
    b.box((12.0, 0.14, 26.0), (0, deck(133) + 0.12, 132.5), "pad")
    b.wire([(math.sin(a) * 4.4, deck(133) + 0.24, 132.5 + math.cos(a) * 4.4) for a in np.linspace(0, math.tau, b.pick(17, 41))], 0.12, "glow")
    for z in np.linspace(48, 92, b.pick(12, 30)):
        b.pair((0.12, 0.24, 1.0), (6.05, 7.8, z), "glow")
    for x in (-1.9, 1.9):
        house(b, (2.4, 2.0, 5.0), (x, 12.1, 86.0), "dark", 0.6, 0.6, 0.4)
    for z in np.linspace(118, 147, b.pick(5, 12)):
        b.pair((0.1, 0.12, 0.7), (6.3, deck(z) + 0.12, z), "glow")
    ship_screws(b, 4.0, -4.4, 134, 1.9, 7)
    if high:
        for z in np.linspace(24, 140, 40):
            b.pair((0.08, 1.4, 0.06), (half(z) + 0.55, deck(z) * 0.62, z), "dark", roll=11)
        for i in range(5):
            b.pair((0.1, 3.6, 0.07), (5.5, 9.4, 50 + i * 9), "dark", roll=-17)
    return b


def heinkel(name, high):
    """He 111 H-6 with its asymmetric glazed nose and elliptical tail surfaces."""
    length = 16.4
    b = Builder(name, length, BOMBER_LENGTH, high, LUFTWAFFE)
    body = Hull([(2.1, 0.74, 0.83, -0.80, 0, 2.2, 2.2), (4.0, 0.83, 0.98, -0.90, 0, 2.3, 2.3), (6.4, 0.83, 1.0, -0.92, 0, 2.2, 2.3), (9.4, 0.66, 0.86, -0.66, 0.05, 2, 2.1), (12.6, 0.42, 0.66, -0.26, 0.15, 2, 2), (15.4, 0.17, 0.45, 0.06, 0.24, 2, 2), (16.3, 0.04, 0.34, 0.18, 0.26, 2, 2)])
    s = np.linspace(2.1, 16.3, b.pick(28, 90))
    n = b.pick(28, 72)
    ring = body.rings(s, n)
    v, f = skin(ring)
    low = v[f][:, :, 1].mean(1) < -0.28
    b.add(v, f[~low], "top")
    b.add(v, f[low], "belly")
    # The nose glazing is offset to starboard, giving the pilot a clearer view.
    nose = Hull([(0.0, 0.06, 0.06, -0.06, -0.12), (0.3, 0.38, 0.36, -0.36, -0.1), (0.9, 0.62, 0.62, -0.61, -0.04), (1.6, 0.72, 0.77, -0.75, 0), (2.12, 0.745, 0.83, -0.80, 0)])
    s = np.linspace(0, 2.12, b.pick(10, 26))
    ring = nose.rings(s, n)
    ring[:, :, 0] += (0.16 * (1 - s / 2.12))[:, None]
    v, f = skin(ring)
    b.add(v, f, "glass")
    for z in b.pick((0.35, 1.0, 1.7), (0.25, 0.6, 1.0, 1.4, 1.8, 2.1)):
        loop = nose.rings(np.array([z]), 32)[0] * [1.012, 1.012, 1] + [0.16 * (1 - z / 2.12), 0, 0]
        b.wire(np.vstack([loop, loop[:1]]), 0.018, "top")
    for i in range(b.pick(8, 14)):
        a = math.tau * i / b.pick(8, 14)
        line = []
        for z in np.linspace(0.05, 2.1, 8):
            half, up, down, axis, _, _ = (float(c[0]) for c in nose.at(z))
            line.append((math.cos(a) * half * 1.01 + 0.16 * (1 - z / 2.12), axis + math.sin(a) * ((up - axis) if math.sin(a) > 0 else (axis - down)) * 1.01, z))
        b.wire(line, 0.016, "top")
    # Straight-tapered wing with dihedral outboard of the engines.
    for side in (1, -1):
        plan = [(0.4, -0.35, 4.0, 4.5, 0.36), (2.7, -0.28, 4.1, 4.2, 0.30), (6.4, 0.18, 4.75, 3.0, 0.18), (9.6, 0.58, 5.35, 1.95, 0.10), (10.9, 0.74, 5.7, 1.2, 0.055), (11.3, 0.79, 6.05, 0.5, 0.025)]
        spans = np.linspace(0, len(plan) - 1, b.pick(9, 22))
        rows = np.array([[np.interp(q, range(len(plan)), [p[i] for p in plan]) for i in range(5)] for q in spans])
        foil = outline(b.pick(20, 44), 0.28, 0.72, 0.03)
        ring = np.stack([np.stack([np.full(len(foil), side * x), y + foil[:, 0] * t, z + foil[:, 1] * c], 1) for x, y, z, c, t in rows])
        v, f = skin(ring)
        normal = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        under = normal[:, 1] < 0
        b.add(v, f[~under], "top")
        b.add(v, f[under], "belly")
        x = side * 7.0
        y, t = np.interp(7.0, rows[:, 0], rows[:, 1]), np.interp(7.0, rows[:, 0], rows[:, 4])
        for size, material, lift in (((0.42, 0.02, 1.5), "white", 0.03), ((1.5, 0.02, 0.42), "white", 0.03), ((0.24, 0.03, 1.5), "dark", 0.036), ((1.5, 0.03, 0.24), "dark", 0.036)):
            b.box(size, (x, y + t + lift, 5.95), material, roll=side * 7)
            b.box(size, (x, y - t - lift, 5.95), material, roll=side * 7)
        # Jumo 211 nacelle, chin radiator, exhausts, and three-bladed airscrew.
        ex = side * 2.7
        b.lathe([(2.35, 0.30), (2.7, 0.42), (3.6, 0.50), (5.2, 0.50), (6.6, 0.36), (8.3, 0.05)], (ex, -0.22, 0), "z", "top")
        b.box((0.66, 0.42, 1.5), (ex, -0.82, 3.7), "belly", taper=(1.15, 1.05))
        b.box((0.56, 0.32, 0.04), (ex, -0.82, 2.94), "dark")
        for i in range(b.pick(3, 6)):
            for offset in (0.47, -0.47):
                b.box((0.1, 0.07, 0.14), (ex + offset, -0.08, 3.0 + i * 0.26), "dark")
        b.propeller((ex, -0.22, 2.2), 1.72, 3, 0.0, 0.9, 0.1, 0.12, material="dark", spinner=0.2)
        b.lathe([(1.72, 0.02), (1.9, 0.2), (2.12, 0.29), (2.36, 0.31)], (ex, -0.22, 0), "z", "yellow")
        # Elliptical tailplane.
        span = np.linspace(0, 1, b.pick(8, 18))
        foil = outline(b.pick(16, 32), 0.3, 0.7, 0.04)
        ring = []
        for q in span:
            chord = 2.4 * math.sqrt(max(1 - q ** 2.6, 0.02))
            ring.append(np.stack([np.full(len(foil), side * (0.1 + q * 3.95)), 0.42 + foil[:, 0] * 0.12 * chord / 2.4, 13.3 + 0.55 * (2.4 - chord) + foil[:, 1] * chord], 1))
        v, f = skin(np.array(ring))
        b.add(v, f, "top")
    ring = []
    foil = outline(b.pick(16, 32), 0.3, 0.7, 0.04)
    for q in np.linspace(0, 1, b.pick(8, 18)):
        chord = 2.5 * math.sqrt(max(1 - q ** 2.4, 0.02))
        ring.append(np.stack([foil[:, 0] * 0.12 * chord / 2.5, np.full(len(foil), 0.3 + q * 2.15), 13.75 + 0.6 * (2.5 - chord) + foil[:, 1] * chord], 1))
    v, f = skin(np.array(ring))
    b.add(v, f, "top")
    # Ventral gondola, dorsal position, guns, tailwheel, and fuselage crosses.
    gondola = Hull([(4.0, 0.1, -0.75, -0.95, -0.85), (4.7, 0.42, -0.7, -1.36, -0.95), (6.8, 0.42, -0.7, -1.4, -0.95), (8.6, 0.12, -0.6, -0.85, -0.72)])
    v, f = skin(gondola.rings(np.linspace(4.0, 8.6, b.pick(12, 28)), b.pick(16, 32)))
    b.add(v, f, "belly")
    canopy = Hull([(6.3, 0.1, 1.0, 0.85, 0.92), (6.8, 0.46, 1.36, 0.7, 0.85), (7.7, 0.46, 1.38, 0.7, 0.85), (8.5, 0.1, 0.95, 0.75, 0.85)])
    v, f = skin(canopy.rings(np.linspace(6.3, 8.5, b.pick(10, 24)), b.pick(16, 32)))
    b.add(v, f, "glass")
    b.tube((0, 1.2, 8.1), (0, 1.5, 9.2), 0.035, "dark")
    b.tube((0, -1.05, 8.3), (0, -1.2, 9.2), 0.035, "dark")
    b.tube((0.16, -0.12, 0.2), (0.16, -0.2, -0.7), 0.035, "dark")
    b.tube((0, 1.0, 5.4), (0, 1.85, 5.6), 0.03, "dark")
    b.wire([(0, 1.85, 5.6), (0, 2.45, 15.0)], 0.012)
    b.lathe([(-0.09, 0.2), (0.09, 0.2)], (0, -0.2, 14.2), "x", "dark")
    z = 10.6
    x = body.side(z, 0.12) + 0.01
    for size, material, lift in (((0.02, 0.24, 0.9), "white", 0), ((0.02, 0.9, 0.24), "white", 0), ((0.03, 0.13, 0.9), "dark", 0.006), ((0.03, 0.9, 0.13), "dark", 0.006)):
        b.pair(size, (x + lift, 0.12, z), material, yaw=-4.5)
    return b


SHIPS = {
    "M1935 MINESWEEPER": minesweeper,
    "KRIVAK I FRIGATE": krivak,
    "UDALOY I DESTROYER": udaloy,
    "WRAITH ESCORT": wraith_escort,
    "HE 111 H-6": heinkel,
}
