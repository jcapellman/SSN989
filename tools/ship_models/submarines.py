"""Submarine class definitions, in metres from the bow with Y = 0 on the hull axis.

Overall dimensions are published figures. Fitting positions follow each class's
documented arrangement and are estimates, not measurements from builders' plans.
"""
import math

import numpy as np

from geometry import Builder, Hull

GAME_LENGTH = 9.2

WARTIME = {"hull": "#6d7f82", "steel": "#74878a", "dark": "#232f33", "light": "#a3b2ad", "deck": "#39464a", "bronze": "#a08a52", "glass": "#8fc0c8"}
UBOAT = {"hull": "#77858a", "steel": "#808f92", "dark": "#262f33", "light": "#a8b4b0", "deck": "#3d4443", "bronze": "#a08a52", "glass": "#8fc0c8"}
POSTWAR = {"hull": "#4d5f66", "steel": "#566a71", "dark": "#1b262b", "light": "#8b9c9d", "deck": "#303d42", "bronze": "#a08a52", "glass": "#8fc0c8"}
NUCLEAR = {"hull": "#222f38", "steel": "#293842", "dark": "#0f181e", "light": "#5c6f79", "deck": "#1d2931", "bronze": "#96834f", "glass": "#7fa9b0"}
SOVIET = {"hull": "#263335", "steel": "#2e3d3f", "dark": "#11191b", "light": "#647674", "deck": "#202c2e", "bronze": "#96834f", "glass": "#7fa9b0"}
ORCA = {"hull": "#335465", "steel": "#3d6275", "dark": "#172c3c", "light": "#7fa3b0", "deck": "#274353", "bronze": "#8d9a8a", "glow": ("#55eadd", "#55eadd")}
WRAITH = {"hull": "#423b58", "steel": "#4d4567", "dark": "#1d1930", "light": "#8379a3", "deck": "#332d47", "bronze": "#8b7f9a", "glow": ("#bd72ff", "#bd72ff")}


def deck_gun(b, z, deck, barrel, bore, forward=True, shield=False, material="light"):
    way = -1 if forward else 1
    b.lathe([(0, 0.75), (0.35, 0.62), (0.9, 0.42), (1.15, 0.5)], (0, deck, z), "y", material)
    y = deck + 1.35
    b.box((0.75, 0.5, 1.3), (0, y, z), "steel")
    b.tube((0, y + 0.1, z), (0, y + 0.1 + barrel * 0.05, z + way * barrel), bore * 1.5, material, end=bore)
    b.tube((0, y + 0.42, z + way * 0.3), (0, y + 0.42, z + way * 1.7), bore * 1.1, "steel")
    b.pair((0.12, 0.5, 0.5), (0.62, y, z - way * 0.2), "steel")
    b.pair((0.35, 0.08, 0.35), (0.75, y - 0.45, z - way * 0.75), "dark")
    if shield:
        b.box((1.9, 1.3, 0.1), (0, y + 0.15, z + way * 0.75), "steel", pitch=way * -12)
    if b.high:
        b.lathe([(-0.05, 0.32), (0.05, 0.32)], (0.75, y + 0.05, z), "x", "dark")
        b.lathe([(-0.05, 0.32), (0.05, 0.32)], (-0.75, y + 0.05, z), "x", "dark")
        b.tube((0.45, y + 0.35, z + way * 0.4), (0.45, y + 0.35, z - way * 0.3), 0.07, "dark")


def flak(b, z, deck, x=0.0, barrels=1, length=1.5, bore=0.05, forward=False, shield=False):
    way = -1 if forward else 1
    b.tube((x, deck, z), (x, deck + 0.95, z), 0.22, "light", end=0.12)
    for i in range(barrels):
        dx = (i - (barrels - 1) / 2) * 0.24
        b.box((0.16, 0.22, 0.8), (x + dx, deck + 1.1, z), "dark")
        b.tube((x + dx, deck + 1.12, z), (x + dx, deck + 1.12 + length * 0.22, z + way * length), bore, "dark")
    if shield:
        for side in (-1, 1):
            b.box((0.5, 0.75, 0.05), (x + side * 0.42, deck + 1.15, z + way * 0.35), "steel", yaw=-side * 14)


def periscope(b, z, base, top, radius=0.13, material="light"):
    b.tube((0, base, z), (0, top - 0.9, z), radius, material)
    b.tube((0, top - 0.9, z), (0, top, z), radius * 0.6, material, end=radius * 0.4)
    b.box((radius, 0.22, radius * 1.6), (0, top, z), "dark")


def limber_holes(b, x_at, y, start, end, size=(0.22, 0.55), count=None):
    """Free-flood slots along the casing foot; high detail doubles the density."""
    n = count or b.pick(20, 52)
    for z in np.linspace(start, end, n):
        b.pair((0.07, size[0], size[1]), (x_at(z), y, z), "dark")


def jumping_wire(b, sail_top, sail_z, bow, stern, bow_y, stern_y, twin_aft=True):
    b.wire([(0, bow_y, bow), (0, sail_top, sail_z[0])], 0.035)
    for side in ((-1, 1) if twin_aft else (0,)):
        b.wire([(side * 0.8, sail_top - 0.3, sail_z[1]), (side * 0.25, stern_y, stern)], 0.035)
    for t in b.pick((0.8,), (0.72, 0.8, 0.88)):
        y, z = bow_y + (sail_top - bow_y) * t, bow + (sail_z[0] - bow) * t
        b.lathe([(-0.2, 0.05), (0, 0.11), (0.2, 0.05)], (0, y, z), "z", "light", sides=8)


def deck_fittings(b, deck, half, start, end, hatches):
    for z in hatches:
        b.lathe([(0, 0.42), (0.12, 0.42), (0.18, 0.3)], (0, deck(z), z), "y", "steel")
    for z in np.linspace(start, end, b.pick(5, 9)):
        b.pair((0.14, 0.2, 0.5), (half(z) * 0.78, deck(z) + 0.1, z), "light")
    if b.high:
        for z in np.arange(start, end, 0.95):
            b.box((half(z) * 1.7, 0.035, 0.12), (0, deck(z) + 0.01, z), "dark")


def torpedo_doors(b, body, z, rows, material="dark"):
    for x_height, length in rows:
        x = body.side(z, x_height)
        slope = math.degrees(math.atan2(body.side(z + 1, x_height) - body.side(z - 1, x_height), 2))
        b.pair((0.07, 0.58, length), (x, x_height, z), material, yaw=slope)


# --- Second World War ---------------------------------------------------------

def fleet_boat(name, high, length, beam, tower, gun, aft_gun=None, front_gun=None):
    b = Builder(name, length, GAME_LENGTH, high, WARTIME)
    r = beam / 2
    k = length / 95.0
    body = Hull([(1.4 * k, 0.12, 3.9, 1.2, 2.8, 2, 1.6), (4 * k, 0.75, 3.5, -1.6, 1.7, 2, 1.6), (9 * k, 1.75, 3.1, -3.4, 0.6, 2, 1.8),
                 (18 * k, 3.2, 3.0, -4.1, -0.1, 2, 2.0), (31 * k, r, 3.0, -4.2, -0.2, 2, 2.2), (57 * k, r, 3.0, -4.2, -0.2, 2, 2.2),
                 (70 * k, 3.4, 2.8, -4.0, 0, 2, 2.0), (82 * k, 2.1, 2.5, -2.5, 0.4, 2, 1.8), (90 * k, 1.0, 2.2, -0.6, 1.0, 2, 1.8), (length, 0.15, 2.0, 0.8, 1.6, 2, 2)])
    b.hull(body)
    deck, half = b.casing([(0, 0.1, 0.06, 5.5, 3.2), (3 * k, 0.95, 0.5, 5.25, 2.4), (9 * k, 1.75, 1.5, 4.85, 1.6), (20 * k, 2.15, 2.75, 4.3, 1.2),
                           (34 * k, 2.3, 3.2, 4.0, 1.2), (60 * k, 2.2, 3.2, 3.9, 1.2), (74 * k, 1.7, 2.6, 3.6, 1.0), (86 * k, 1.05, 1.3, 3.2, 1.0), (94 * k, 0.4, 0.3, 2.9, 1.6)])
    b.casing([(4 * k, 0.8, 0.8, deck(4 * k) + 0.06, deck(4 * k) - 0.2), (20 * k, 1.9, 1.9, deck(20 * k) + 0.06, 4.0), (60 * k, 1.95, 1.95, 3.97, 3.7), (88 * k, 0.75, 0.75, 3.2, 2.9)], "deck", node="Fittings_deck", sections=1)
    foot = lambda z: 0.62 * half(z) + 0.38 * body.side(z, 2.2) + 0.12
    limber_holes(b, lambda z: max(foot(z), body.side(z, 2.5)) + 0.02, 2.55, 11 * k, 82 * k)
    if high:
        limber_holes(b, lambda z: max(foot(z), body.side(z, 2.5)) + 0.0, 3.15, 13 * k, 78 * k, (0.16, 0.3), 60)
    deck_fittings(b, deck, half, 7 * k, 86 * k, (13 * k, 24 * k, 62 * k, 74 * k))
    b.railing([(0.7, deck(3), 3 * k), (1.6, deck(10), 10 * k), (2.0, deck(22), 24 * k)], 1.0)
    b.railing([(2.05, deck(62), 63 * k), (1.5, deck(78), 78 * k), (0.8, deck(88), 88 * k)], 1.0)
    # Rigged-out bow planes, stern planes, single rudder below, twin screws on struts.
    b.fin((1.4, 1.7, 8.5 * k, 2.6, 0.18), (4.9, 1.6, 9.0 * k, 1.9, 0.1), mirror=True)
    b.fin((0.6, -0.3, 87.2 * k, 3.4, 0.2), (4.3, -0.3, 88.2 * k, 2.2, 0.1), mirror=True)
    b.fin((0, 0.6, 90.2 * k, 3.3, 0.2), (0, -3.7, 90.6 * k, 2.6, 0.14))
    for side in (1, -1):
        x = side * 2.0
        b.tube((x * 0.8, -1.9, 76 * k), (x, -2.0, 86 * k), 0.2, "steel")
        b.tube((side * 0.6, -0.4, 84.8 * k), (x, -2.0, 85 * k), 0.13, "steel")
        b.propeller((x, -2.0, 86.4 * k), 1.25, 4, side * 0.25, side * 1.1, 0.42)
    torpedo_doors(b, body, 5.2 * k, [(1.6, 2.2), (0.5, 2.0), (-0.6, 1.6)])
    b.pair((0.12, 0.7, 0.8), (body.side(7 * k, 3.0) + 0.35, 3.4, 7 * k), "dark")
    b.tube((0, deck(1), 1.0 * k), (0, deck(1) + 2.0, 0.8 * k), 0.05, "light")
    tower(b, deck, k)
    if aft_gun is not None:
        deck_gun(b, aft_gun * k, deck(aft_gun * k), gun[0], gun[1], forward=False)
    if front_gun is not None:
        deck_gun(b, front_gun * k, deck(front_gun * k), gun[0], gun[1], forward=True)
    return b


def shears(b, z, base, top, covered):
    """Twin periscope supports; early boats carried plated-over ribbed shears."""
    if covered:
        b.sail([(base, z - 1.9, z + 2.4, 0.75), (base + (top - base) * 0.6, z - 1.5, z + 1.9, 0.6), (top, z - 1.2, z + 1.5, 0.5)], "steel", 0.35, 0.5, 0.2)
        for y in np.linspace(base + 0.4, top - 0.4, b.pick(4, 7)):
            b.sail([(y - 0.05, z - 1.95, z + 2.35, 0.8), (y + 0.05, z - 1.95, z + 2.35, 0.8)], "dark", 0.35, 0.5, 0.2)
    else:
        for dz in (-0.75, 0.75):
            b.tube((0, base, z + dz), (0, top, z + dz), 0.42, "steel", end=0.24)
        for side in (-1, 1):
            b.tube((side * 0.85, base, z - 0.2), (side * 0.12, top - 0.6, z - 0.4), 0.09, "light")
        for t in (0.45, 0.75):
            b.box((1.3, 0.08, 1.9), (0, base + (top - base) * t, z), "steel")
    periscope(b, z - 0.75, top, top + 3.4)
    periscope(b, z + 0.75, top, top + 2.2)


def radar_mast(b, z, base, top, dish=True):
    b.tube((0, base, z), (0, top, z), 0.13, "light", end=0.08)
    if dish:
        b.lathe([(0, 0.62), (0.12, 0.55), (0.2, 0.15)], (0, top + 0.3, z), "z", "light", sides=b.pick(12, 24))
    else:
        for y in (0, 0.45):
            b.box((1.7, 0.06, 0.06), (0, top - y, z), "light")


def sargo_tower(b, deck, k):
    y = deck(40 * k) - 0.1
    b.sail([(y, 33.5 * k, 48.5 * k, 1.75), (y + 2.6, 33.8 * k, 48.3 * k, 1.7)], "steel", 0.22, 0.4, 0.45)
    b.sail([(y + 2.4, 33.7 * k, 43.4 * k, 1.72), (y + 5.1, 34.2 * k, 43.0 * k, 1.6)], "steel", 0.3, 0.4, 0.5)
    b.tub(y + 5.0, y + 6.3, 34.1 * k, 39.2 * k, 1.68, floor=y + 5.2, nose=0.4)
    shears(b, 40.8 * k, y + 5.0, y + 9.2, True)
    b.railing([(1.45, y + 2.6, 43.6 * k), (1.35, y + 2.6, 46.5 * k), (0.85, y + 2.6, 48.2 * k)])
    for z in (44.6, 47.0):
        flak(b, z * k, y + 2.6, length=1.3)
    for i in range(5):
        b.pair((0.07, 0.42, 0.42), (1.45 - 0.07 * (4 - i) ** 1.3, y + 4.35, (34.7 + i * 0.72) * k), "glass")
    b.ladder(1.72, y, y + 2.5, 45.5 * k)
    radar_mast(b, 43.2 * k, y + 5, y + 9.6, False)


def gato_tower(b, deck, k):
    y = deck(41 * k) - 0.1
    b.sail([(y, 35.5 * k, 51.0 * k, 1.7), (y + 2.5, 35.7 * k, 50.6 * k, 1.65)], "steel", 0.22, 0.45, 0.3)
    b.sail([(y + 2.3, 35.6 * k, 44.4 * k, 1.68), (y + 4.0, 35.9 * k, 44.0 * k, 1.6)], "steel", 0.3, 0.4, 0.5)
    b.tub(y + 3.9, y + 5.2, 35.8 * k, 40.8 * k, 1.66, floor=y + 4.1, nose=0.4)
    shears(b, 42.0 * k, y + 3.9, y + 8.6, True)
    b.tub(y + 2.4, y + 2.75, 44.2 * k, 50.6 * k, 1.75, floor=y + 2.55, nose=0.2, tail=0.4, tail_width=0.5)
    b.railing([(1.6, y + 2.7, 44.8 * k), (1.6, y + 2.7, 47.8 * k), (0.9, y + 2.7, 50.4 * k)])
    flak(b, 46.2 * k, y + 2.6, length=1.6, shield=True)
    flak(b, 48.9 * k, y + 2.6, length=1.6)
    for i in range(4):
        b.pair((0.07, 0.4, 0.4), (1.5 - 0.09 * (3 - i) ** 1.4, y + 3.35, (36.4 + i * 0.7) * k), "glass")
    b.ladder(1.67, y, y + 2.4, 47.0 * k)
    radar_mast(b, 44.6 * k, y + 2.6, y + 8.2)
    radar_mast(b, 43.8 * k, y + 5, y + 9.7, False)


def cutdown_tower(b, deck, k, late):
    """Balao and Tench: low fairwater narrowing aft beneath an overhanging gun deck."""
    y = deck(41 * k) - 0.1
    b.sail([(y, 36.5 * k, 47.5 * k, 1.55), (y + 2.5, 36.7 * k, 47.0 * k, 1.5)], "steel", 0.28, 0.6, 0.08)
    b.tub(y + 2.4, y + 4.7, 37.6 * k, 42.0 * k, 1.5, floor=y + 3.5, nose=0.4, tail_width=0.75)
    b.tub(y + 2.2, y + 2.6, 33.4 * k, 38.0 * k, 1.75, floor=y + 2.4, nose=0.4, tail=0.2, tail_width=0.8, overhang=(35.8 * k, 38.0 * k, 1.1))
    b.tub(y + 2.2, y + 2.6, 43.6 * k, 50.0 * k, 1.85, floor=y + 2.4, nose=0.15, tail=0.4, tail_width=0.55, overhang=(43.6 * k, 47.5 * k, 0.8))
    shears(b, 43.0 * k, y + 2.5, y + 7.9, False)
    b.railing([(1.65, y + 2.6, 44.4 * k), (1.7, y + 2.6, 47.2 * k), (1.05, y + 2.6, 49.8 * k)])
    b.railing([(1.6, y + 2.6, 37.4 * k), (1.5, y + 2.6, 35.0 * k), (0.8, y + 2.6, 33.7 * k)])
    if late:
        flak(b, 35.4 * k, y + 2.4, length=2.5, bore=0.08, forward=True)
        flak(b, 47.2 * k, y + 2.4, length=2.5, bore=0.08)
    else:
        flak(b, 35.4 * k, y + 2.4, length=2.5, bore=0.08, forward=True)
        flak(b, 46.2 * k, y + 2.4, 0, 2, 1.6)
        flak(b, 48.6 * k, y + 2.4, length=1.6, shield=True)
    b.ladder(1.45, y, y + 2.3, 41.0 * k)
    radar_mast(b, 44.9 * k, y + 2.5, y + (8.6 if late else 7.8))
    radar_mast(b, 45.9 * k, y + 2.5, y + (9.9 if late else 9.2), late)


def type_vii(name, high, length, variant):
    b = Builder(name, length, GAME_LENGTH, high, UBOAT)
    k = length / 67.1
    atlantic = variant == "41"
    body = Hull([(1.2 * k, 0.08, 3.2, 0.2, 1.8, 2, 1.7), (4 * k, 0.6, 2.9, -2.2, 0.8, 2, 1.7), (9 * k, 1.35, 2.5, -2.7, 0.1, 2, 1.9), (17 * k, 2.15, 2.35, -2.75, -0.1, 2, 2.1),
                 (26 * k, 2.35, 2.35, -2.8, 0, 2, 2.2), (40 * k, 2.35, 2.35, -2.8, 0, 2, 2.2), (50 * k, 1.95, 2.2, -2.5, 0, 2, 2), (59 * k, 1.05, 1.9, -1.5, 0.4, 2, 1.8), (length, 0.12, 1.75, 0.5, 1.2, 2, 2)])
    b.hull(body)
    # The external saddle tanks give the class its characteristic midship bulge.
    tank = Hull([(17.5 * k, 0.12, 0.2, -0.9, -0.35), (21 * k, 0.75, 0.85, -1.75, -0.4), (27 * k, 1.05, 1.15, -2.0, -0.4), (38 * k, 1.05, 1.15, -2.0, -0.4), (44.5 * k, 0.7, 0.8, -1.7, -0.4), (49 * k, 0.1, 0.1, -0.8, -0.3)], offset=2.05)
    b.hull(tank, sides=b.pick(20, 52), rings=b.pick(24, 80), mirror=True)
    bow = 4.5 if atlantic else 4.0
    deck, half = b.casing([(0, 0.08, 0.05, bow, 2.2), (3 * k, 0.6 if atlantic else 0.45, 0.35, bow - 0.15, 1.6), (9 * k, 1.05, 0.95, 3.6, 1.3), (18 * k, 1.35, 1.7, 3.3, 1.2), (30 * k, 1.6, 2.05, 3.2, 1.1),
                           (42 * k, 1.4, 1.9, 3.1, 1.1), (54 * k, 0.85, 1.25, 2.75, 1.0), (66 * k, 0.15, 0.12, 2.4, 1.0)])
    b.casing([(3 * k, 0.4, 0.4, deck(3 * k) + 0.05, 3.5), (18 * k, 1.15, 1.15, deck(18 * k) + 0.05, 3.0), (42 * k, 1.2, 1.2, 3.15, 2.9), (62 * k, 0.35, 0.35, deck(62 * k) + 0.05, 2.2)], "deck", node="Fittings_deck", sections=1)
    limber_holes(b, lambda z: half(z) * 0.5 + max(half(z), body.side(z, 1.9)) * 0.5 + 0.12, 2.25, 6 * k, 57 * k, (0.2, 0.42))
    if high:
        limber_holes(b, lambda z: half(z) + 0.06, 2.75, 12 * k, 50 * k, (0.13, 0.26), 54)
    deck_fittings(b, deck, half, 7 * k, 58 * k, (14 * k, 40 * k, 51 * k))
    torpedo_doors(b, body, 4.6 * k, [(0.7, 1.8), (-0.6, 1.5)])
    b.fin((0.7, -1.6, 5.0 * k, 1.9, 0.14), (2.6, -1.6, 5.3 * k, 1.3, 0.07), mirror=True)
    b.fin((0.35, -1.0, 61.6 * k, 2.3, 0.14), (2.9, -1.0, 62.3 * k, 1.5, 0.07), mirror=True)
    for side in (1, -1):
        x = side * 1.25
        b.tube((x * 0.85, -1.2, 53 * k), (x, -1.35, 60.2 * k), 0.14, "steel")
        b.tube((side * 0.3, 0.1, 59.3 * k), (x, -1.35, 59.5 * k), 0.09, "steel")
        b.propeller((x, -1.35, 60.4 * k), 0.81, 3, side * 0.3, side * 1.1, 0.5)
        b.fin((x, -0.2, 63.0 * k, 1.7, 0.1), (x, -2.35, 63.2 * k, 1.35, 0.06))
    y = deck(31 * k) - 0.1
    b.sail([(y, 27.6 * k, 34.2 * k, 1.25), (y + 1.3, 27.7 * k, 34.0 * k, 1.25), (y + 2.3, 27.6 * k, 33.6 * k, 1.35)], "steel", 0.32, 0.45, 0.4)
    # Spray deflectors at mid-height and rim, bridge bulwark, attack and sky periscopes.
    b.tub(y + 1.35, y + 1.5, 27.4 * k, 32.0 * k, 1.42, floor=y + 1.4, nose=0.4, wall=0.2)
    b.tub(y + 2.2, y + 3.5, 27.5 * k, 32.6 * k, 1.42, floor=y + 2.35, nose=0.4, tail=0.3)
    b.tub(y + 3.4, y + 3.52, 27.25 * k, 32.3 * k, 1.58, floor=y + 3.45, nose=0.4, wall=0.25)
    b.tube((0, y + 2.3, 29.6 * k), (0, y + 4.3, 29.6 * k), 0.28, "steel", end=0.2)
    b.tube((0, y + 2.3, 31.2 * k), (0, y + 4.0, 31.2 * k), 0.28, "steel", end=0.2)
    periscope(b, 29.6 * k, y + 4.2, y + 6.6, 0.1)
    periscope(b, 31.2 * k, y + 3.9, y + 5.6, 0.1)
    b.tube((0, y + 2.3, 28.6 * k), (0, y + 3.9, 28.6 * k), 0.16, "dark")
    if atlantic:
        b.tub(y + 2.1, y + 2.35, 32.2 * k, 35.6 * k, 1.95, floor=y + 2.2, nose=0.15, tail=0.35, tail_width=0.6, overhang=(32.2 * k, 34.4 * k, 1.0))
        b.tub(y + 1.0, y + 1.25, 34.8 * k, 39.0 * k, 1.75, floor=y + 1.1, nose=0.12, tail=0.4, tail_width=0.55, overhang=(34.8 * k, 38.0 * k, 0.9))
        for x in (-1.0, 1.0):
            flak(b, 33.9 * k, y + 2.2, x, 2, 1.3, 0.045, shield=True)
        flak(b, 37.0 * k, y + 1.1, 0, 1, 2.4, 0.08, shield=True)
        b.railing([(1.8, y + 2.3, 32.8 * k), (1.75, y + 2.3, 34.6 * k), (1.15, y + 2.3, 35.4 * k)], 0.9)
        b.railing([(1.6, y + 1.2, 35.6 * k), (1.5, y + 1.2, 37.6 * k), (0.95, y + 1.2, 38.8 * k)], 0.9)
        b.tube((-1.2, 3.1, 25.8 * k), (-1.2, 3.1, 19.0 * k), 0.14, "light")
        b.lathe([(-0.35, 0.2), (0, 0.3), (0.35, 0.2)], (-1.2, 3.1, 19.0 * k), "z", "dark", sides=14)
    else:
        rear = 35.8 if variant == "B" else 36.6
        b.tub(y + 1.95, y + 2.2, 32.4 * k, rear * k, 1.25 if variant == "B" else 1.55, floor=y + 2.05, nose=0.15, tail=0.45, tail_width=0.5, overhang=(32.4 * k, 34.2 * k, 0.8))
        flak(b, (rear - 1.6) * k, y + 2.05, 0, 1, 1.35)
        w = 1.1 if variant == "B" else 1.4
        b.railing([(w, y + 2.15, 32.9 * k), (w, y + 2.15, (rear - 1.6) * k), (w * 0.62, y + 2.15, (rear - 0.2) * k)], 0.95)
        deck_gun(b, 23.6 * k, deck(23.6 * k), 3.9, 0.075)
        if variant == "B":
            for side in (-1, 1):
                b.tube((side * 1.15, 3.0, 44 * k), (side * 0.95, 2.8, 52 * k), 0.2, "steel")
    if variant != "41":
        b.box((0.06, 0.95, 2.2), (0, deck(1.5) + 0.35, 1.5 * k), "steel", pitch=-14)
        for i in range(4):
            b.box((0.07, 0.24, 0.12), (0, deck(1.5) + 0.55 + i * 0.13, (0.75 + i * 0.5) * k), "dark", pitch=35)
    jumping_wire(b, y + 3.6, (27.7 * k, 33.0 * k), 2.5 * k, 63 * k, deck(2.5) + 0.3, deck(63 * k))
    return b


def type_xxi(name, high):
    length = 76.7
    b = Builder(name, length, GAME_LENGTH, high, UBOAT)
    body = Hull([(0.3, 0.12, 3.0, -0.2, 1.4, 2, 2), (3, 1.0, 3.3, -2.3, 0.6, 2.2, 2), (9, 2.2, 3.35, -3.4, 0.3, 2.4, 2.2), (18, 3.05, 3.4, -3.8, 0.4, 2.5, 2.1), (30, 3.3, 3.4, -3.9, 0.5, 2.5, 2.0),
                 (45, 3.25, 3.4, -3.8, 0.5, 2.5, 2.0), (56, 2.5, 3.2, -3.0, 0.5, 2.3, 1.9), (66, 1.25, 2.85, -1.5, 0.7, 2.1, 1.8), (74, 0.4, 2.3, -0.5, 0.9, 2, 2), (length, 0.08, 1.8, 0.2, 1.0, 2, 2)])
    b.hull(body)
    deck, half = b.casing([(0.6, 0.1, 0.08, 3.6, 2.0), (6, 0.85, 1.0, 3.75, 2.8), (20, 1.4, 2.0, 3.8, 2.6), (46, 1.4, 2.0, 3.8, 2.6), (62, 0.8, 1.0, 3.35, 2.4), (73, 0.15, 0.15, 2.7, 2.0)])
    limber_holes(b, lambda z: body.side(z, 1.9) + 0.02, 1.9, 10, 62, (0.2, 0.5))
    if high:
        limber_holes(b, lambda z: body.side(z, -0.3) + 0.02, -0.3, 14, 58, (0.16, 0.35), 40)
    deck_fittings(b, deck, half, 8, 64, (15, 25, 52, 60))
    torpedo_doors(b, body, 3.8, [(1.5, 1.9), (0.4, 1.9), (-0.7, 1.7)])
    y = 3.6
    b.sail([(y, 28.0, 43.0, 1.35), (y + 1.2, 28.3, 42.4, 1.25), (y + 3.2, 28.9, 41.3, 1.05)], "steel", 0.22, 0.42, 0.15, round_top=0.45)
    for z, way in ((30.4, -1), (39.4, 1)):
        b.lathe([(0, 0.95), (0.3, 0.95), (0.75, 0.6), (0.9, 0.0)], (0, y + 2.95, z), "y", "steel")
        for x in (-0.2, 0.2):
            b.tube((x, y + 3.35, z), (x, y + 3.6, z + way * 1.75), 0.05, "dark")
    b.tub(y + 3.0, y + 3.5, 32.3, 34.4, 0.75, floor=y + 3.1, nose=0.5, tail=0.5)
    periscope(b, 35.3, y + 3.1, y + 5.9)
    periscope(b, 36.4, y + 3.1, y + 5.2)
    b.tube((0, y + 3, 37.5), (0, y + 4.9, 37.5), 0.22, "light")
    b.lathe([(0, 0.3), (0.45, 0.42), (0.9, 0.25)], (0, y + 4.7, 37.5), "y", "dark", sides=16)
    b.tube((0, y + 3, 34.7), (0, y + 4.6, 34.7), 0.07, "light")
    for z in np.linspace(31.0, 40.0, b.pick(6, 12)):
        b.pair((0.06, 0.3, 0.4), (1.27, y + 0.7, z), "dark")
    b.fin((1.6, 2.2, 8.2, 2.0, 0.14), (3.6, 2.2, 8.7, 1.4, 0.07), mirror=True)
    b.fin((0.5, 0, 68.8, 3.4, 0.18), (4.0, 0, 70.4, 2.0, 0.09), mirror=True)
    b.fin((0, 0.5, 71.6, 3.0, 0.16), (0, -3.0, 72.4, 2.3, 0.1))
    b.fin((0, 1.6, 71.0, 4.2, 0.16), (0, 3.6, 73.2, 2.0, 0.1))
    for side in (1, -1):
        x = side * 1.7
        b.tube((x * 0.8, -1.0, 62), (x, -1.0, 69.2), 0.26, "steel", end=0.18)
        b.propeller((x, -1.0, 69.4), 1.1, 3, side * 0.5, side * 1.1, 0.5)
    return b


# --- Cold War -------------------------------------------------------------------

def soviet_s(name, high):
    length = 77.8
    b = Builder(name, length, GAME_LENGTH, high, POSTWAR)
    body = Hull([(1.5, 0.1, 3.2, 0.3, 2.0, 2, 1.7), (5, 0.75, 2.9, -2.1, 0.8, 2, 1.7), (12, 1.8, 2.6, -2.8, 0.1, 2, 1.9), (24, 3.05, 2.5, -3.0, -0.2, 2, 2.1), (34, 3.2, 2.5, -3.0, -0.2, 2, 2.2), (46, 3.1, 2.5, -3.0, -0.2, 2, 2.1),
                 (58, 2.2, 2.3, -2.5, 0, 2, 2), (69, 1.0, 2.0, -1.2, 0.5, 2, 1.8), (length, 0.12, 1.8, 0.6, 1.2, 2, 2)])
    b.hull(body)
    deck, half = b.casing([(0, 0.08, 0.05, 4.7, 2.6), (4, 0.65, 0.45, 4.4, 1.8), (12, 1.2, 1.3, 3.85, 1.4), (24, 1.6, 2.3, 3.45, 1.2), (44, 1.6, 2.4, 3.35, 1.2), (60, 1.0, 1.5, 3.0, 1.1), (76, 0.2, 0.15, 2.5, 1.2)])
    limber_holes(b, lambda z: max(half(z), body.side(z, 2.0)) * 0.97 + 0.06, 2.35, 7, 66, (0.24, 0.42))
    deck_fittings(b, deck, half, 8, 66, (15, 46, 58))
    torpedo_doors(b, body, 5.0, [(1.0, 1.9), (-0.5, 1.7)])
    y = deck(36) - 0.1
    b.sail([(y, 30.6, 42.2, 1.3), (y + 2.0, 30.8, 41.8, 1.3)], "steel", 0.2, 0.4, 0.3)
    b.sail([(y + 1.8, 31.0, 38.2, 1.3), (y + 3.3, 31.2, 38.0, 1.35)], "steel", 0.3, 0.4, 0.45)
    b.tub(y + 3.2, y + 4.5, 31.1, 36.2, 1.42, floor=y + 3.4, nose=0.4)
    b.railing([(1.15, y + 2.0, 38.6), (1.1, y + 2.0, 40.4), (0.7, y + 2.0, 41.7)])
    flak(b, 40.0, y + 2.0, 0, 1, 2.2, 0.07)
    deck_gun(b, 27.6, deck(27.6), 5.0, 0.09)
    b.tub(deck(27) - 0.05, deck(27) + 0.35, 25.2, 30.4, 1.95, floor=deck(27) + 0.1, nose=0.3, tail=0.2, tail_width=0.8)
    b.tube((0, y + 3.3, 34.0), (0, y + 6.0, 34.0), 0.34, "steel", end=0.24)
    b.tube((0, y + 3.3, 35.4), (0, y + 5.6, 35.4), 0.34, "steel", end=0.24)
    periscope(b, 34.0, y + 6.0, y + 8.2)
    periscope(b, 35.4, y + 5.6, y + 7.2)
    b.fin((0.9, -0.6, 6.0, 2.2, 0.15), (3.3, -0.6, 6.5, 1.5, 0.08), mirror=True)
    b.fin((0.4, -0.6, 70.8, 2.6, 0.15), (3.2, -0.6, 71.7, 1.7, 0.08), mirror=True)
    b.fin((0, 0.6, 73.2, 2.7, 0.16), (0, -2.9, 73.6, 2.1, 0.1))
    for side in (1, -1):
        x = side * 1.5
        b.tube((x * 0.85, -1.4, 61), (x, -1.55, 69.4), 0.17, "steel")
        b.propeller((x, -1.55, 69.6), 1.0, 3, side * 0.3, side * 1.1, 0.48)
    b.box((0.08, 1.0, 2.4), (0, deck(1.5) + 0.35, 1.6), "steel", pitch=-14)
    jumping_wire(b, y + 5.8, (33.8, 35.6), 2.6, 73, deck(2.6) + 0.4, deck(73), False)
    return b


def whiskey(name, high):
    length = 76.0
    b = Builder(name, length, GAME_LENGTH, high, SOVIET)
    body = Hull([(0.6, 0.12, 3.1, 0.2, 2.0, 2, 1.8), (4, 0.95, 2.9, -2.0, 0.7, 2, 1.8), (11, 2.1, 2.7, -2.8, 0, 2, 2), (22, 3.05, 2.7, -3.0, -0.1, 2, 2.1), (44, 3.15, 2.7, -3.0, -0.1, 2, 2.1), (57, 2.2, 2.5, -2.5, 0.1, 2, 2),
                 (68, 0.95, 2.2, -1.1, 0.6, 2, 1.8), (length, 0.12, 1.8, 0.6, 1.2, 2, 2)])
    b.hull(body)
    deck, half = b.casing([(0, 0.1, 0.08, 4.5, 2.4), (4, 0.95, 0.8, 4.3, 1.9), (12, 1.45, 1.6, 3.9, 1.6), (24, 1.6, 2.3, 3.6, 1.4), (46, 1.55, 2.3, 3.5, 1.4), (62, 0.9, 1.4, 3.05, 1.2), (74, 0.2, 0.18, 2.5, 1.2)])
    limber_holes(b, lambda z: max(half(z), body.side(z, 2.1)) * 0.97 + 0.07, 2.5, 7, 65, (0.2, 0.6))
    deck_fittings(b, deck, half, 8, 65, (14, 47, 57))
    torpedo_doors(b, body, 4.2, [(1.2, 1.9), (-0.3, 1.8)])
    y = deck(35) - 0.1
    b.sail([(y, 29.4, 42.2, 1.35), (y + 1.4, 29.6, 41.6, 1.3), (y + 3.0, 29.9, 40.6, 1.2)], "steel", 0.22, 0.5, 0.15, round_top=0.3)
    b.sail([(y + 2.8, 30.1, 37.6, 1.18), (y + 4.5, 30.7, 37.0, 1.0)], "steel", 0.3, 0.5, 0.25, round_top=0.35)
    for i in range(4):
        b.pair((0.07, 0.4, 0.42), (1.02 - 0.09 * (3 - i) ** 1.4, y + 3.7, 31.1 + i * 0.65), "glass")
    periscope(b, 33.6, y + 4.3, y + 7.4)
    periscope(b, 34.7, y + 4.3, y + 6.5)
    b.tube((0, y + 4.2, 35.9), (0, y + 6.2, 35.9), 0.24, "light")
    b.box((0.5, 0.65, 0.9), (0, y + 6.3, 35.9), "dark")
    b.lathe([(0, 0.55), (0.1, 0.5), (0.18, 0.1)], (0, y + 5.4, 36.9), "z", "light", sides=16)
    b.tube((0, y + 4.2, 36.9), (0, y + 5.4, 36.9), 0.09, "light")
    b.fin((1.0, 1.1, 6.6, 2.1, 0.15), (3.4, 1.1, 7.1, 1.5, 0.08), mirror=True)
    b.fin((0.4, -0.7, 69.6, 2.6, 0.15), (3.1, -0.7, 70.6, 1.7, 0.08), mirror=True)
    b.fin((0, 0.6, 71.8, 2.7, 0.16), (0, -2.8, 72.2, 2.1, 0.1))
    for side in (1, -1):
        x = side * 1.5
        b.tube((x * 0.85, -1.4, 60), (x, -1.5, 68.0), 0.17, "steel")
        b.propeller((x, -1.5, 68.2), 0.95, 4, side * 0.4, side * 1.1, 0.42)
    b.lathe([(0, 0.7), (0.9, 0.7), (1.25, 0.35)], (0, deck(6), 6.0), "y", "steel")
    b.railing([(0.7, deck(4), 4), (1.35, deck(14), 14), (1.45, deck(24), 24)], 0.95)
    return b


def nautilus(name, high):
    length = 97.5
    b = Builder(name, length, GAME_LENGTH, high, NUCLEAR)
    body = Hull([(0, 0.3, 3.6, 0.6, 2.2, 2, 2), (2.5, 1.5, 3.9, -1.4, 1.3, 2.2, 2), (8, 2.8, 3.9, -3.3, 0.4, 2.2, 2), (18, 3.9, 3.9, -4.15, 0, 2, 2), (30, 4.25, 3.95, -4.25, 0, 2, 2), (62, 4.25, 3.9, -4.25, 0, 2, 2), (76, 3.2, 3.5, -3.3, 0.1, 2, 2),
                 (88, 1.55, 2.8, -1.5, 0.6, 2, 2), (length, 0.15, 1.6, 0.4, 1.0, 2, 2)], rounded=(1.4, 0))
    b.hull(body)
    deck, half = b.casing([(1.2, 0.5, 0.6, 4.5, 3.2), (6, 1.4, 1.7, 4.75, 3.2), (20, 1.9, 2.6, 4.75, 2.9), (60, 1.9, 2.6, 4.7, 2.9), (76, 1.3, 1.9, 4.2, 2.5), (90, 0.3, 0.4, 3.0, 2.0)])
    limber_holes(b, lambda z: half(z) * 0.55 + body.side(z, 3.2) * 0.45 + 0.2, 3.65, 8, 82, (0.2, 0.7))
    deck_fittings(b, deck, half, 8, 82, (16, 27, 52, 66))
    torpedo_doors(b, body, 4.6, [(1.8, 2.0), (0.5, 2.0), (-0.8, 1.8)])
    y = deck(38) - 0.15
    b.sail([(y, 31.4, 44.4, 1.35), (y + 2.6, 31.7, 43.6, 1.3), (y + 5.6, 32.0, 42.3, 1.15)], "steel", 0.22, 0.55, 0.1, round_top=0.5)
    for i in range(3):
        b.pair((0.07, 0.4, 0.42), (1.05 - 0.09 * (2 - i) ** 1.4, y + 4.9, 32.9 + i * 0.7), "glass")
    b.pair((0.03, 1.1, 0.3), (1.3, y + 2.6, 34.3), "light")
    b.pair((0.03, 1.1, 0.3), (1.31, y + 2.6, 35.3), "light")
    b.pair((0.03, 1.1, 0.3), (1.31, y + 2.6, 36.3), "light")
    masts(b, y + 5.4, [(34.8, 2.9, "scope"), (36.0, 2.2, "scope"), (37.4, 2.4, "radar"), (38.9, 1.8, "snorkel"), (40.2, 1.9, "whip")])
    b.fin((2.2, 2.9, 7.6, 2.6, 0.2), (5.9, 2.9, 8.2, 1.9, 0.1), mirror=True)
    b.fin((0.6, 0, 87.4, 4.0, 0.24), (5.3, 0, 89.4, 2.6, 0.12), mirror=True)
    b.fin((0, 1.5, 88.6, 4.4, 0.22), (0, 4.9, 91.2, 2.4, 0.12))
    b.fin((0, 0, 88.6, 4.2, 0.22), (0, -4.6, 90.6, 2.6, 0.12))
    for side in (1, -1):
        x = side * 2.3
        b.tube((x * 0.8, -0.9, 77), (x, -0.9, 87.6), 0.3, "steel", end=0.22)
        b.propeller((x, -0.9, 87.8), 1.5, 5, side * 0.5, side * 1.1, 0.36)
    return b


# --- Modern nuclear boats ---------------------------------------------------------

def teardrop(length, half, up, down, nose, tail_start, casing=0.0, tail_power=1.7, blunt=2.0, end=0.35):
    """Body of revolution (or oval) with an ellipsoidal bow and a tapering run aft."""
    rows = []
    for s in np.concatenate([nose * (1 - np.cos(np.linspace(0, math.pi / 2, 16))), np.linspace(nose, tail_start, 6)[1:], np.linspace(tail_start, length, 14)[1:]]):
        q = 1.0
        if s < nose:
            q = max(1 - (1 - s / nose) ** blunt, 1e-4) ** (1 / blunt)
        elif s > tail_start:
            q = 1 - (1 - end / half) * ((s - tail_start) / (length - tail_start)) ** tail_power
        rows.append((s, half * q, up * q, -down * q, 0, 2 + casing * q, 2))
    return Hull(rows)


def masts(b, top, items):
    for z, height, kind in items:
        if kind == "scope":
            periscope(b, z, top - 0.3, top + height, 0.16)
        elif kind == "radar":
            b.tube((0, top - 0.3, z), (0, top + height, z), 0.14, "light")
            b.box((1.5, 0.3, 0.2), (0, top + height, z), "light")
        elif kind == "snorkel":
            b.sail([(top - 0.3, z - 0.55, z + 0.65, 0.28), (top + height, z - 0.55, z + 0.65, 0.28)], "light", 0.4, 0.6, 0.1)
            b.box((0.62, 0.35, 0.9), (0, top + height, z), "dark")
        elif kind == "photonic":
            b.tube((0, top - 0.3, z), (0, top + height * 0.7, z), 0.2, "light")
            b.lathe([(0, 0.2), (0.3, 0.27), (0.7, 0.24), (0.9, 0.0)], (0, top + height * 0.7, z), "y", "dark", sides=16)
        else:
            b.tube((0, top - 0.3, z), (0, top + height, z), 0.06, "light", end=0.03)


def nuclear_deck(b, body, hatches, start, end, vents=None):
    for z in hatches:
        b.lathe([(-0.06, 0.5), (0.05, 0.5), (0.09, 0.42)], (0, body.top(z), z), "y", "dark")
    if b.high:
        for z in np.linspace(start, end, 16):
            b.pair((0.12, 0.05, 0.34), (0.75, body.top(z, 0.75) + 0.01, z), "dark")
    for z in vents or ():
        b.pair((0.8, 0.05, 1.0), (1.4, body.top(z, 1.4) + 0.01, z), "dark", roll=-14)


def cruciform(b, z, spans, chord, thick=0.32, sweep=1.6, root=0.4, upper=None):
    """Horizontal stabilisers plus upper and lower rudders."""
    side, down = spans
    up = upper or down
    tip = chord * 0.62
    b.fin((root, 0, z, chord, thick), (side, 0, z + sweep, tip, thick * 0.5), mirror=True)
    b.fin((0, root, z, chord, thick), (0, up, z + sweep, tip, thick * 0.5))
    b.fin((0, -root, z, chord, thick), (0, -down, z + sweep, tip, thick * 0.5))
    if b.high:
        b.pair((side - root - 0.8, 0.03, 0.06), ((side + root) / 2, thick * 0.72, z + sweep * 0.5 + chord * 0.55), "dark")


def pumpjet(b, at, radius, length, blades=9):
    """Shrouded rotor with a ring of fixed stator vanes ahead of it."""
    b.duct((0, at[1], at[2]), radius, length)
    b.propeller((at[0], at[1], at[2] + length * 0.45), radius * 0.84, blades, 0.5, 1.0, 0.26, 0.24)
    for i in range(b.pick(6, 13)):
        a = math.tau * i / b.pick(6, 13)
        c, s = math.cos(a), math.sin(a)
        b.fin((at[0] + c * radius * 0.2, at[1] + s * radius * 0.2, at[2] + 0.1, length * 0.24, 0.06),
              (at[0] + c * radius * 0.95, at[1] + s * radius * 0.95, at[2] + 0.1, length * 0.24, 0.05), "dark")


def draft_marks(b, body, z):
    for i in range(6):
        y = -1.2 + i * 0.55
        b.pair((0.04, 0.22, 0.34), (body.side(z, y) + 0.01, y, z), "light")


def sturgeon(name, high):
    length = 89.0
    b = Builder(name, length, GAME_LENGTH, high, NUCLEAR)
    body = teardrop(length, 4.85, 4.85, 4.85, 13, 52, tail_power=1.75)
    b.hull(body)
    nuclear_deck(b, body, (17, 40, 55), 14, 66, (12,))
    # The tall sail with mid-height fairwater planes is the class signature.
    b.sail([(3.9, 23.2, 33.4, 1.2), (5.2, 23.5, 33.0, 1.12), (12.2, 24.2, 31.9, 0.95)], "steel", 0.28, 0.62, 0.05, round_top=0.45)
    b.fin((0.8, 8.1, 25.6, 3.3, 0.26), (5.8, 8.1, 26.4, 2.2, 0.13), mirror=True)
    masts(b, 12.1, [(26.2, 2.6, "scope"), (27.2, 2.1, "scope"), (28.3, 1.8, "radar"), (29.4, 1.5, "snorkel"), (30.4, 1.8, "whip")])
    cruciform(b, 78.0, (5.8, 4.9), 4.6, upper=5.4)
    b.tube((1.6, 4.55, 38), (1.6, 3.9, 62), 0.2, "steel")
    b.propeller((0, 0, 87.6), 2.3, 7, 0.75, 1.1, 0.27)
    torpedo_doors(b, body, 20.0, [(-1.2, 3.0), (-2.4, 3.0)])
    return b


def los_angeles(name, high):
    length = 110.3
    b = Builder(name, length, GAME_LENGTH, high, NUCLEAR)
    body = teardrop(length, 5.0, 5.0, 5.0, 9.5, 82, tail_power=1.8, blunt=2.1)
    b.hull(body)
    nuclear_deck(b, body, (20, 46, 70), 12, 84, (10.5, 15, 86))
    # Flight I: fairwater planes and no vertical launch tubes, which arrived with SSN-719.
    b.sail([(4.4, 27.2, 36.0, 1.15), (5.4, 27.4, 35.7, 1.05), (9.7, 27.7, 35.0, 0.92)], "steel", 0.3, 0.6, 0.05, round_top=0.4)
    b.fin((0.7, 7.5, 28.6, 3.0, 0.24), (5.2, 7.5, 29.3, 2.0, 0.12), mirror=True)
    masts(b, 9.6, [(29.4, 2.8, "scope"), (30.3, 2.3, "scope"), (31.3, 1.9, "radar"), (32.4, 1.5, "snorkel"), (33.4, 1.9, "whip")])
    # The long towed-array fairing runs along the starboard shoulder.
    b.tube((3.0, 4.05, 41), (3.0, 4.05, 82), 0.27, "steel")
    b.tube((3.0, 4.05, 82), (1.6, 2.7, 95), 0.27, "steel", end=0.16)
    b.lathe([(-1.2, 0.05), (0, 0.27)], (3.0, 4.05, 41), "z", "steel")
    cruciform(b, 98.0, (6.1, 5.0), 5.0, upper=5.3)
    b.propeller((0, 0, 108.8), 2.35, 7, 0.85, 1.1, 0.26)
    torpedo_doors(b, body, 19.0, [(-1.4, 3.2), (-2.6, 3.2)])
    return b


def seawolf(name, high):
    length = 107.6
    b = Builder(name, length, GAME_LENGTH, high, NUCLEAR)
    body = teardrop(length, 6.1, 6.1, 6.1, 11, 76, tail_power=1.8, blunt=2.15, end=1.0)
    b.hull(body)
    nuclear_deck(b, body, (24, 50, 68), 14, 80, (12, 84))
    b.sail([(5.3, 27.8, 42.0, 1.5), (6.4, 30.0, 41.4, 1.3), (11.0, 30.6, 40.4, 1.1)], "steel", 0.28, 0.6, 0.05, round_top=0.45, smooth=12)
    b.sail([(5.4, 25.2, 32.0, 0.55), (6.2, 27.2, 32.0, 0.5), (7.2, 28.9, 32.0, 0.45), (8.6, 30.2, 32.0, 0.35)], "steel", 0.6, 0.2, 0.9, smooth=10)
    masts(b, 10.9, [(32.4, 2.6, "scope"), (33.6, 2.2, "scope"), (34.9, 1.8, "radar"), (36.4, 1.6, "snorkel"), (37.8, 1.8, "whip")])
    b.fin((4.2, 1.4, 18.4, 3.0, 0.24), (8.0, 1.4, 19.4, 2.0, 0.12), mirror=True)
    # Six-fin stern: planes, rudders, and two angled lower surfaces for towed arrays.
    cruciform(b, 95.0, (6.7, 5.9), 5.0, root=1.0)
    b.fin((0.8, -0.8, 95.4, 4.4, 0.26), (4.6, -4.6, 97.0, 2.8, 0.14), mirror=True)
    pumpjet(b, (0, 0, 103.4), 2.55, 4.2)
    torpedo_doors(b, body, 22.0, [(-0.4, 3.4), (-1.7, 3.4), (1.0, 3.4), (2.2, 3.2)])
    for z in (44, 57, 70):
        b.pair((0.1, 1.5, 6.0), (body.side(z, 0.6) + 0.02, 0.6, z), "dark")
    return b


def virginia(name, high, payload_tubes, marks=False):
    length = 114.9
    b = Builder(name, length, GAME_LENGTH, high, NUCLEAR)
    # Block III replaced the spherical sonar and its dome with a blunter array bow.
    body = teardrop(length, 5.2, 5.2, 5.2, 9.0 if payload_tubes else 10.5, 84, tail_power=1.85, blunt=2.35 if payload_tubes else 2.1, end=0.95)
    b.hull(body)
    nuclear_deck(b, body, (26, 48, 72), 24, 86, (23.5, 88))
    b.sail([(4.6, 30.2, 40.6, 1.2), (5.6, 30.8, 40.2, 1.05), (10.0, 31.0, 39.4, 0.95)], "steel", 0.3, 0.6, 0.05, round_top=0.4, smooth=10)
    b.sail([(4.7, 28.6, 32.5, 0.5), (5.4, 29.6, 32.5, 0.45), (6.6, 30.8, 32.5, 0.35)], "steel", 0.6, 0.2, 0.9, smooth=8)
    masts(b, 9.9, [(32.6, 2.4, "photonic"), (33.7, 2.0, "photonic"), (34.9, 1.8, "radar"), (36.2, 1.4, "snorkel"), (37.4, 1.8, "whip")])
    if payload_tubes:
        for z in (15.0, 18.6):
            b.lathe([(-0.12, 1.3), (0.07, 1.3), (0.1, 1.18)], (0, body.top(z) - 0.02, z), "y", "light")
            b.lathe([(-0.1, 1.12), (0.13, 1.12), (0.17, 0.95)], (0, body.top(z) - 0.02, z), "y", "dark")
    else:
        for i in range(6):
            z = 13.2 + i * 1.35
            for x in (-0.75, 0.75):
                y = body.top(z, x)
                b.lathe([(-0.1, 0.52), (0.04, 0.52), (0.06, 0.45)], (x, y, z), "y", "light")
                b.lathe([(-0.1, 0.42), (0.08, 0.42), (0.11, 0.32)], (x, y, z), "y", "dark")
    b.fin((3.9, 1.2, 21.0, 2.8, 0.22), (7.4, 1.2, 21.9, 1.9, 0.11), mirror=True)
    cruciform(b, 101.5, (6.2, 5.1), 5.0, root=0.9)
    b.fin((6.1, -1.5, 103.4, 2.9, 0.14), (6.1, 1.5, 103.4, 2.9, 0.14), mirror=True)
    pumpjet(b, (0, 0, 110.4), 2.35, 4.4)
    torpedo_doors(b, body, 26.0, [(-0.6, 3.2), (-1.8, 3.2)])
    for z in (44, 58, 72):
        b.pair((0.09, 1.3, 5.0), (body.side(z, 0.4) + 0.02, 0.4, z), "dark")
    for side in (1, -1):
        b.box((0.5, 0.18, 16), (side * 2.6, body.top(56, 2.6), 56), "steel", roll=-side * 30)
    if marks:
        draft_marks(b, body, 98.0)
        draft_marks(b, body, 9.6)
    return b


def victor(name, high, third):
    length = 106.0 if third else 92.5
    b = Builder(name, length, GAME_LENGTH, high, SOVIET)
    plug = length - 92.5
    body = teardrop(length, 5.0, 5.0, 5.0, 15, 54 + plug, tail_power=1.8, casing=0.25)
    b.hull(body)
    nuclear_deck(b, body, (16, 44 + plug, 60 + plug), 14, 70 + plug, (12,))
    z = 28.0 + plug * 0.75
    b.sail([(4.2, z - 2.0, z + 17.0, 1.9), (5.2, z, z + 15.6, 1.6), (6.8, z + 0.9, z + 14.0, 1.35), (8.9, z + 1.9, z + 11.6, 1.05)], "steel", 0.35, 0.62, 0.05, round_top=0.7, smooth=16)
    masts(b, 8.7, [(z + 4.0, 2.4, "scope"), (z + 5.0, 1.9, "scope"), (z + 6.2, 1.9, "radar"), (z + 7.5, 1.4, "snorkel"), (z + 8.6, 1.7, "whip")])
    b.pair((0.08, 0.35, 1.2), (0.82, 8.0, z + 3.9), "glass", yaw=9)
    b.fin((4.0, 1.2, 22 + plug * 0.4, 3.2, 0.26), (7.9, 1.2, 23.2 + plug * 0.4, 2.2, 0.13), mirror=True)
    stern = 80.0 + plug
    cruciform(b, stern, (5.9, 5.0), 5.0, upper=5.6)
    # Two-bladed auxiliary propulsors on the stabiliser tips.
    for side in (1, -1):
        b.pod((side * 4.6, 0, stern + 4.6), 2.6, 0.32)
        b.box((0.14, 1.5, 0.2), (side * 4.6, 0, stern + 5.9), "bronze", roll=side * 35)
    if third:
        b.fin((0, 5.0, stern + 1.2, 3.6, 0.24), (0, 6.6, stern + 1.6, 3.2, 0.2))
        b.pod((0, 7.4, stern + 3.2), 7.6, 1.15, "steel")
        b.propeller((0, 0, length - 2.0), 2.1, 4, 0.6, 1.1, 0.32, tandem=0.95)
        for at in (38, 62):
            b.pair((0.09, 0.9, 5.0), (body.side(at, 1.5) + 0.02, 1.5, at), "dark")
    else:
        b.propeller((0, 0, length - 1.3), 2.35, 5, 0.5, 1.1, 0.36)
    for zz in np.linspace(34 + plug * 0.4, 66 + plug, b.pick(9, 22)):
        b.pair((0.07, 0.24, 0.9), (body.side(zz, -2.4) + 0.02, -2.4, zz), "dark")
    torpedo_doors(b, body, 5.5, [(1.2, 1.8), (0.1, 1.8)])
    return b


def akula(name, high, improved):
    length = 110.3
    b = Builder(name, length, GAME_LENGTH, high, SOVIET)
    body = teardrop(length, 6.8, 5.6, 5.6, 14, 66, tail_power=1.75, casing=0.35, blunt=2.1)
    b.hull(body)
    nuclear_deck(b, body, (18, 34, 74), 16, 82, (13, 80))
    # Long, low sail blended into the hull at its foot.
    b.sail([(4.5, 41.0, 77.0, 3.3), (5.4, 44.0, 74.5, 2.3), (6.6, 45.6, 72.0, 1.75), (8.4, 46.6, 68.5, 1.45), (10.2, 47.6, 63.5, 1.1)], "steel", 0.22, 0.72, 0.05, round_top=0.8, smooth=20)
    masts(b, 10.0, [(50.5, 2.5, "scope"), (52.0, 2.0, "scope"), (53.8, 2.0, "radar"), (55.6, 1.5, "snorkel"), (57.4, 1.8, "whip")])
    b.pair((0.08, 0.4, 1.5), (0.93, 9.2, 49.9), "glass", yaw=8)
    b.pair((0.07, 1.4, 3.8), (1.5, 8.0, 56.0), "dark", roll=9)
    b.fin((5.6, 1.4, 26.0, 3.2, 0.26), (9.0, 1.4, 27.1, 2.2, 0.13), mirror=True)
    cruciform(b, 95.0, (7.4, 5.8), 5.4, upper=6.4)
    b.fin((0, 5.6, 96.4, 4.0, 0.28), (0, 7.4, 96.9, 3.6, 0.24))
    # Teardrop towed-array dispenser carried on the upper rudder.
    b.pod((0, 8.4, 99.0), 9.2, 1.4, "steel")
    for side in (1, -1):
        b.pod((side * 7.3, 0, 98.6), 3.2, 0.3)
    b.propeller((0, 0, 108.7), 2.4, 7, 0.9, 1.1, 0.27)
    if improved:
        # Wake sensors on the sail front and bow, plus external decoy tubes.
        for i, y in enumerate((6.9, 7.8, 8.7)):
            b.tube((0, y, 47.0), (0, y, 44.9 + i * 0.45), 0.09, "light")
            b.pair((0.7, 0.07, 0.28), (0.45, y, 45.4 + i * 0.45), "light")
        for x in (-0.6, 0.6):
            b.tube((x, body.top(20, x) - 0.1, 20), (x, body.top(20, x) + 1.1, 20), 0.09, "light")
            b.box((0.5, 0.07, 0.3), (x, body.top(20, x) + 1.1, 20), "light")
        for i in range(3):
            b.pair((0.1, 0.62, 2.0), (body.side(9.5, 2.6 - i * 0.85) + 0.01, 2.6 - i * 0.85, 9.5), "light", yaw=20)
        draft_marks(b, body, 90.0)
    for zz in np.linspace(30, 86, b.pick(10, 26)):
        b.pair((0.07, 0.26, 1.0), (body.side(zz, -3.0) + 0.02, -3.0, zz), "dark")
    torpedo_doors(b, body, 6.0, [(1.2, 1.9), (0.0, 1.9)])
    return b


def yasen(name, high, modernised):
    length = 130.0 if modernised else 139.2
    b = Builder(name, length, GAME_LENGTH, high, SOVIET)
    cut = 139.2 - length
    body = teardrop(length, 6.5, 6.0, 6.0, 16, 92 - cut, tail_power=1.8, casing=0.4, blunt=2.15, end=0.5)
    b.hull(body)
    nuclear_deck(b, body, (22, 38, 100 - cut), 18, 104 - cut, (16, 104 - cut))
    z = 47.0 - cut * 0.55
    b.sail([(5.0, z - 3.5, z + 21.0, 2.6), (6.1, z, z + 19.5, 1.9), (8.0, z + 1.6, z + 17.6, 1.55), (10.8, z + 3.2, z + 14.6, 1.2)], "steel", 0.3, 0.65, 0.05, round_top=0.7, smooth=16)
    masts(b, 10.6, [(z + 5.6, 2.4, "photonic"), (z + 6.8, 2.2, "scope"), (z + 8.2, 1.9, "radar"), (z + 9.8, 1.5, "snorkel"), (z + 11.4, 1.8, "whip")])
    b.pair((0.08, 0.4, 1.4), (0.98, 9.8, z + 5.1), "glass", yaw=8)
    # Eight vertical launchers sit in two rows on a raised deck behind the sail.
    start = z + 22.5
    top = body.top(start)
    b.casing([(start - 5, 0.5, 0.9, top + 0.02, top - 0.9), (start - 1, 2.4, 3.1, top + 0.32, top - 1.1), (start + 13, 2.4, 3.1, top + 0.32, top - 1.1), (start + 21, 0.4, 0.8, top - 0.2, top - 1.4)], "steel", node="Fittings_steel", sections=1)
    for i in range(4):
        for x in (-1.15, 1.15):
            at = (x, top + 0.31, start + 1.2 + i * 3.1)
            b.lathe([(-0.1, 1.05), (0.06, 1.05), (0.09, 0.95)], at, "y", "light")
            b.lathe([(-0.1, 0.9), (0.11, 0.9), (0.15, 0.72)], at, "y", "dark")
    b.fin((5.4, 1.6, 32 - cut * 0.4, 3.4, 0.27), (9.1, 1.6, 33.2 - cut * 0.4, 2.3, 0.13), mirror=True)
    stern = length - 17.0
    cruciform(b, stern, (7.6, 6.0), 5.8, upper=7.0)
    for side in (1, -1):
        b.fin((side * 7.5, -1.3, stern + 1.9, 3.3, 0.16), (side * 7.5, 1.3, stern + 1.9, 3.3, 0.16))
    b.pod((0, 7.1, stern + 3.6), 5.6, 0.42, "steel")
    b.propeller((0, 0, length - 1.8), 2.5, 7, 1.0, 1.1, 0.27)
    # Torpedo tubes are amidships, angled outboard; the bow is given over to sonar.
    for i in range(b.pick(4, 5)):
        b.pair((0.09, 0.7, 2.8), (body.side(40 - cut * 0.5 + (i % 2) * 3.4, 1.4 - i * 0.8) + 0.02, 1.4 - i * 0.8, 40 - cut * 0.5 + (i % 2) * 3.4), "dark")
    for zz in ((58, 76) if modernised else (62, 78, 92)):
        b.pair((0.09, 1.5, 7.0), (body.side(zz - cut, -0.4) + 0.02, -0.4, zz - cut), "dark")
    if modernised:
        draft_marks(b, body, length - 22)
    return b


# --- Fictional future craft ---------------------------------------------------------

def orca(name, high, length, beam, flight):
    b = Builder(name, length, GAME_LENGTH, high, ORCA)
    r = beam / 2
    body = teardrop(length, r, r * 0.66, r * 0.62, 20, length * 0.55, tail_power=1.7, blunt=1.9, end=2.2, casing=-0.15)
    b.hull(body)
    z = length * 0.3
    b.sail([(r * 0.5, z - 6, z + 26, r * 0.42), (r * 0.72, z - 1, z + 22, r * 0.27), (r * 0.66 + 3.4 - flight * 0.2, z + 4, z + 15, r * 0.14)], "steel", 0.3, 0.68, 0.04, round_top=0.6, smooth=16)
    top = r * 0.66 + 3.2 - flight * 0.2
    masts(b, top, [(z + 8, 1.8, "photonic"), (z + 9.6, 1.4, "photonic"), (z + 11.4, 1.2, "snorkel")])
    b.fin((r * 0.85, 0.2, length * 0.2, 6.0, 0.4), (r + 4.2, 0.4, length * 0.2 + 3.2, 2.6, 0.16), mirror=True)
    # Swept lateral wings grow with each flight; the X-tail is common to all.
    b.fin((r * 0.7, -0.3, length * 0.46, 15.0, 0.6), (r + 4.0 + flight * 1.6, -0.9, length * 0.46 + 11, 5.0, 0.2), mirror=True)
    for sy in (1, -1):
        b.fin((1.6, sy * 1.0, length * 0.84, 7.0, 0.4), (7.2, sy * 5.6, length * 0.84 + 4.6, 3.6, 0.18), mirror=True)
    for x in (-r * 0.36, r * 0.36):
        b.pod((x, 0, length * 0.86), length * 0.2, 1.7, "hull")
        future_drive(b, (x, 0, length * 0.935), 2.0, 5.0)
    future_lights(b, body, length, 0.16, 0.78, flight + 1)
    for i in range(3 + flight * 2):
        zz = length * 0.55 + i * 2.6
        b.pair((1.5, 0.12, 1.8), (1.4, body.top(zz, 1.4), zz), "dark", roll=-10)
    if flight >= 2:
        b.pair((1.6, 1.3, 11.0), (r * 0.93, -r * 0.2, length * 0.34), "dark", taper=(0.5, 0.75))
    if flight >= 3:
        b.fin((r * 0.55, r * 0.35, length * 0.6, 9, 0.4), (r * 0.95, r * 0.95 + 1.5, length * 0.6 + 6, 3.6, 0.16), mirror=True)
    return b


def future_drive(b, at, radius, length):
    # Offset ducts cannot use the centred pump-jet helper's shroud position.
    b.duct(at, radius, length)
    b.propeller((at[0], at[1], at[2] + length * 0.4), radius * 0.84, 9, 0.6 * (1 if at[0] > 0 else -1), 1.0 if at[0] > 0 else -1.0, 0.26, 0.26, spinner=0.6)


def future_lights(b, body, length, start, end, rows):
    n = b.pick(14, 40)
    zs = np.linspace(length * start, length * end, n + 1)
    for z0, z1 in zip(zs[:-1], zs[1:]):
        z = (z0 + z1) / 2
        slope = math.degrees(math.atan2(body.side(z1, 0.3) - body.side(z0, 0.3), z1 - z0))
        b.pair((0.12, 0.22, (z1 - z0) * 0.72), (body.side(z, 0.3) + 0.02, 0.3, z), "glow", yaw=slope)
    for i in range(rows):
        z = length * 0.13 + i * 2.2
        b.box((2.6 - i * 0.2, 0.1, 0.3), (0, body.top(z) + 0.02, z), "glow")


def wraith(name, high, length, beam, mark):
    b = Builder(name, length, GAME_LENGTH, high, WRAITH)
    r = beam / 2
    rows = []
    for t, w, u, d in ((0, 0.03, 0.03, 0.03), (0.05, 0.3, 0.3, 0.28), (0.14, 0.66, 0.68, 0.6), (0.3, 0.96, 1, 0.92), (0.45, 1, 1, 1), (0.62, 0.86, 0.84, 0.85), (0.82, 0.5, 0.52, 0.5), (1, 0.16, 0.18, 0.18)):
        rows.append((t * length, r * w, r * 0.58 * u, -r * 0.52 * d, 0, 1.28, 1.35))
    body = Hull(rows)
    b.hull(body, crease=24)
    # Autonomous craft: a sensor ridge instead of a crewed sail, with faceted wings.
    ridge = r * 0.56
    b.sail([(ridge - 1.2, length * 0.26, length * 0.62, 1.5), (ridge + 1.8 + mark * 0.2, length * 0.36, length * 0.52, 0.5)], "steel", 0.6, 0.4, 0.04, blunt=1.05)
    b.tube((0, ridge + 1.5, length * 0.44), (0, ridge + 3.6, length * 0.44), 0.12, "light", end=0.04)
    b.fin((r * 0.6, 0, length * 0.36, length * 0.24, 0.55), (r + 2.4 + mark * 1.7, -0.8 - mark * 0.35, length * 0.55, length * 0.055, 0.15), mirror=True, nose=0.5, tail=0.5)
    b.fin((r * 0.4, 0, length * 0.12, 6.5, 0.35), (r * 0.62 + 3.6, 0.5, length * 0.12 + 5.0, 1.8, 0.12), mirror=True, nose=0.5, tail=0.5)
    b.fin((1.2, 0.8, length * 0.84, 7.0, 0.35), (4.8, 6.0, length * 0.84 + 5.2, 2.8, 0.14), mirror=True, nose=0.5, tail=0.5)
    b.fin((1.2, -0.8, length * 0.84, 6.0, 0.35), (3.8, -4.0, length * 0.84 + 4.6, 2.6, 0.14), mirror=True, nose=0.5, tail=0.5)
    for x in (-r * 0.33, r * 0.33):
        b.pod((x, 0, length * 0.86), length * 0.2, 1.5, "hull")
        future_drive(b, (x, 0, length * 0.935), 1.7, 4.6)
    future_lights(b, body, length, 0.1, 0.8, 1)
    b.pair((0.35, 0.5, 2.4), (body.side(length * 0.05, 0.4) + 0.05, 0.4, length * 0.05), "glow", yaw=24)
    # Drone cells: one extra pair of recessed bays per mark.
    for i in range(mark + 1):
        z = length * 0.5 + i * 5.0
        b.pair((2.0, 0.2, 3.6), (r * 0.42, body.top(z, r * 0.42) + 0.02, z), "dark", roll=-28)
    if mark == 4:
        reactor_ring(b, body, length * 0.66, r)
        b.pair((1.8, 1.5, 14.0), (r * 0.72, -r * 0.24, length * 0.36), "dark", taper=(0.5, 0.7))
    return b


def reactor_ring(b, body, z, r):
    n = b.pick(28, 72)
    ring = body.rings(np.array([z - 0.6, z + 0.6]), n)
    centre = np.array([0, 0, z])
    loops = [ring[0] * [1.01, 1.01, 1], (ring[0] - centre) * [1.09, 1.09, 0.6] + centre, (ring[1] - centre) * [1.09, 1.09, 0.6] + centre, ring[1] * [1.01, 1.01, 1]]
    from geometry import skin
    v, f = skin(np.array(loops))
    b.add(v, f, "glow", crease=30)


def abyssal(name, high):
    length, beam = 150.0, 25.0
    b = Builder(name, length, GAME_LENGTH, high, ORCA)
    r = beam / 2
    body = teardrop(length, r, r * 0.6, r * 0.56, 34, length * 0.5, tail_power=1.6, blunt=1.8, end=3.2, casing=-0.2)
    b.hull(body)
    z = 46
    b.sail([(r * 0.42, z - 10, z + 40, 5.0), (r * 0.62, z - 2, z + 33, 3.0), (r * 0.6 + 4.6, z + 6, z + 22, 1.4)], "steel", 0.3, 0.68, 0.04, round_top=0.9, smooth=18)
    masts(b, r * 0.6 + 4.4, [(z + 11, 2.4, "photonic"), (z + 13, 1.9, "photonic"), (z + 15.4, 1.5, "snorkel")])
    # Manta wings with armoured roots, twin tails, and exposed reactor rings.
    b.fin((r * 0.7, -0.2, 50, 44, 1.5), (r + 13, -2.2, 84, 9, 0.35), mirror=True)
    b.fin((r * 0.7, 0.3, 26, 11, 0.6), (r + 5.5, 0.9, 33, 4, 0.2), mirror=True)
    for sy, reach in ((1, 9.0), (-1, 6.6)):
        b.fin((2.4, sy * 1.6, 124, 12, 0.6), (8.0, sy * reach, 133, 5.4, 0.24), mirror=True)
    for x in (-4.6, 4.6):
        b.pod((x, 0, 128), 32, 3.0, "hull")
        future_drive(b, (x, 0, 139.5), 3.3, 8.0)
    for at in (78, 84.5, 91):
        reactor_ring(b, body, at, r)
    future_lights(b, body, length, 0.14, 0.5, 4)
    for i in range(4):
        b.pair((2.6, 1.8, 6.4), (r * 0.8, -r * 0.26, 38 + i * 8.0), "dark", taper=(0.55, 0.8))
    for i in range(8):
        zz = 97 + i * 3.0
        b.pair((2.0, 0.14, 2.1), (1.9, body.top(zz, 1.9) + 0.02, zz), "dark", roll=-8)
        b.pair((1.5, 0.18, 0.25), (1.9, body.top(zz, 1.9) + 0.06, zz), "glow", roll=-8)
    return b


CLASSES = {
    "SARGO CLASS": lambda n, h: fleet_boat(n, h, 94.6, 8.2, sargo_tower, (3.8, 0.075), aft_gun=54),
    "GATO CLASS": lambda n, h: fleet_boat(n, h, 95.0, 8.3, gato_tower, (3.8, 0.075), aft_gun=56),
    "BALAO CLASS": lambda n, h: fleet_boat(n, h, 95.0, 8.3, lambda b, d, k: cutdown_tower(b, d, k, False), (3.2, 0.12), aft_gun=55.5),
    "TENCH CLASS": lambda n, h: fleet_boat(n, h, 95.0, 8.3, lambda b, d, k: cutdown_tower(b, d, k, True), (3.2, 0.12), aft_gun=55.5, front_gun=28),
    "TYPE VIIB": lambda n, h: type_vii(n, h, 66.5, "B"),
    "TYPE VIIC": lambda n, h: type_vii(n, h, 67.1, "C"),
    "TYPE VIIC/41": lambda n, h: type_vii(n, h, 67.1, "41"),
    "TYPE XXI": type_xxi,
    "S CLASS": soviet_s,
    "WHISKEY CLASS": whiskey,
    "NAUTILUS": nautilus,
    "STURGEON CLASS": sturgeon,
    "LOS ANGELES CLASS": los_angeles,
    "VICTOR I CLASS": lambda n, h: victor(n, h, False),
    "VICTOR III CLASS": lambda n, h: victor(n, h, True),
    "SEAWOLF CLASS": seawolf,
    "VIRGINIA CLASS": lambda n, h: virginia(n, h, False),
    "VIRGINIA BLOCK III": lambda n, h: virginia(n, h, True),
    "VIRGINIA BLOCK IV": lambda n, h: virginia(n, h, True, True),
    "AKULA I CLASS": lambda n, h: akula(n, h, False),
    "IMPROVED AKULA": lambda n, h: akula(n, h, True),
    "YASEN CLASS": lambda n, h: yasen(n, h, False),
    "YASEN-M CLASS": lambda n, h: yasen(n, h, True),
    "ORCA FLIGHT I": lambda n, h: orca(n, h, 108.0, 13.0, 1),
    "ORCA FLIGHT II": lambda n, h: orca(n, h, 115.0, 14.0, 2),
    "ORCA FLIGHT III": lambda n, h: orca(n, h, 122.0, 16.0, 3),
    "SSN 989 ABYSSAL": abyssal,
    "WRAITH I": lambda n, h: wraith(n, h, 95.0, 12.0, 1),
    "WRAITH II": lambda n, h: wraith(n, h, 105.0, 13.0, 2),
    "WRAITH III": lambda n, h: wraith(n, h, 115.0, 15.0, 3),
    "WRAITH IV": lambda n, h: wraith(n, h, 130.0, 18.0, 4),
}
