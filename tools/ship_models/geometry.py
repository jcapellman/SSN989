"""Mesh primitives and a small GLB writer for the ship model authoring tool.

Authoring frame, in metres: +X starboard, +Y up, +Z aft (measured from the bow).
"""
import json
import math
import struct

import numpy as np

TAU = math.tau


def pchip(xs, ys, x):
    """Monotone cubic interpolation, so hull lines never overshoot their stations."""
    xs, ys, x = np.asarray(xs, float), np.asarray(ys, float), np.asarray(x, float)
    h = np.diff(xs)
    d = np.diff(ys) / h
    m = np.zeros(len(xs))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(xs) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2)
    t = np.clip((x - xs[i]) / h[i], 0, 1)
    return ((1 + 2 * t) * (1 - t) ** 2 * ys[i] + t * (1 - t) ** 2 * h[i] * m[i]
            + t * t * (3 - 2 * t) * ys[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])


def face_normals(v, f):
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return n


def orient(v, f):
    """Closed meshes wind outward when their signed volume is positive."""
    c = v.mean(axis=0)
    a, b, d = v[f[:, 0]] - c, v[f[:, 1]] - c, v[f[:, 2]] - c
    return f[:, ::-1] if np.einsum("ij,ij->i", a, np.cross(b, d)).sum() < 0 else f


def shade(v, f, uv, crease):
    """Split vertices across creases and return positions, normals, UVs, and faces."""
    fn = face_normals(v, f)
    area = np.linalg.norm(fn, axis=1)
    keep = area > 1e-10
    f, fn, area = f[keep], fn[keep], area[keep]
    unit = fn / area[:, None]
    _, weld = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    corner_vertex = f.reshape(-1)
    corner_face = np.repeat(np.arange(len(f)), 3)
    ids = weld[corner_vertex]
    order = np.argsort(ids, kind="stable")
    _, start, count = np.unique(ids[order], return_index=True, return_counts=True)
    size = np.repeat(count, count)
    left = np.repeat(np.arange(len(order)), size)
    first = np.repeat(np.repeat(start, count), size)
    offset = np.arange(len(left)) - np.repeat(np.cumsum(size) - size, size)
    a, b = order[left], order[first + offset]
    fa, fb = corner_face[a], corner_face[b]
    near = np.einsum("ij,ij->i", unit[fa], unit[fb]) >= math.cos(math.radians(crease))
    normal = np.zeros((len(corner_vertex), 3))
    np.add.at(normal, a[near], fn[fb[near]])
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
    data = np.hstack([v[corner_vertex], normal, uv[corner_vertex]])
    _, index, inverse = np.unique(np.round(data, 4), axis=0, return_index=True, return_inverse=True)
    return data[index, :3], data[index, 3:6], data[index, 6:8], inverse.reshape(-1, 3), keep


def grid_faces(rows, columns):
    i, j = np.meshgrid(np.arange(rows - 1), np.arange(columns - 1), indexing="ij")
    a = (i * columns + j).reshape(-1)
    b = a + columns
    return np.vstack([np.stack([a, b, a + 1], 1), np.stack([a + 1, b, b + 1], 1)])


def skin(rings):
    """Skin closed cross-sections (rings x points x 3) and cap both ends."""
    rings = np.asarray(rings, float)
    n, m = rings.shape[:2]
    closed = np.concatenate([rings, rings[:, :1]], axis=1)
    v = [closed.reshape(-1, 3)]
    f = [grid_faces(n, m + 1)]
    base = n * (m + 1)
    for ring, flip in ((closed[0], False), (closed[-1], True)):
        v.append(np.vstack([ring[:-1].mean(axis=0), ring]))
        i = np.arange(m)
        cap = np.stack([np.full(m, base), base + 1 + i, base + 2 + i], 1)
        f.append(cap[:, ::-1] if flip else cap)
        base += m + 2
    v, f = np.vstack(v), np.vstack(f)
    return v, orient(v, f)


class Hull:
    """A lofted body: half-beam, crown, keel, axis height, and fullness by station.

    Fullness 2 is an ellipse, larger values are boxier, smaller values are finer.
    """

    def __init__(self, stations, offset=0.0, rounded=(0.0, 0.0)):
        self.table = np.array([list(s) + [2.0] * (7 - len(s)) for s in stations], float)
        self.offset = offset
        self.rounded = rounded
        self.start, self.end = self.table[0, 0], self.table[-1, 0]

    def at(self, s):
        s = np.atleast_1d(np.asarray(s, float))
        columns = [pchip(self.table[:, 0], self.table[:, i], s) for i in range(1, 7)]
        scale = np.ones(len(s))
        nose, tail = self.rounded
        if nose:
            q = np.clip(1 - (s - self.start) / nose, 0, 1)
            scale *= np.sqrt(np.maximum(1 - q * q, 1e-4))
        if tail:
            q = np.clip(1 - (self.end - s) / tail, 0, 1)
            scale *= np.sqrt(np.maximum(1 - q * q, 1e-4))
        half, top, bottom, axis, upper, lower = columns
        return half * scale, axis + (top - axis) * scale, axis + (bottom - axis) * scale, axis, upper, lower

    def rings(self, s, sides):
        half, top, bottom, axis, upper, lower = (c[:, None] for c in self.at(s))
        a = TAU * np.arange(sides) / sides
        c, n = np.cos(a)[None], np.sin(a)[None]
        p = np.where(n >= 0, upper, lower)
        x = self.offset + half * np.sign(c) * np.abs(c) ** (2 / p)
        y = axis + np.where(n >= 0, top - axis, axis - bottom) * np.sign(n) * np.abs(n) ** (2 / p)
        return np.stack([x, y, np.broadcast_to(np.asarray(s)[:, None], x.shape)], 2)

    def side(self, s, y):
        """Starboard surface X at station s and height y."""
        half, top, bottom, axis, upper, lower = (float(c[0]) for c in self.at(s))
        reach, p = (top - axis, upper) if y >= axis else (axis - bottom, lower)
        q = min(abs(y - axis) / max(reach, 1e-6), 1.0)
        return self.offset + half * (1 - q ** p) ** (1 / p)

    def top(self, s, x=0.0):
        half, top, _, axis, upper, _ = (float(c[0]) for c in self.at(s))
        q = min(abs(x - self.offset) / max(half, 1e-6), 1.0)
        return axis + (top - axis) * (1 - q ** upper) ** (1 / upper)


def outline(count, nose, tail, tail_width, blunt=2.0):
    """Unit plan of a sail or fin: (thickness -1..1, chord 0..1), starting at the nose."""
    half = count // 2
    u = (1 - np.cos(np.pi * np.arange(half + 1) / half)) / 2
    w = np.ones_like(u)
    front = u < nose
    w[front] = (1 - (1 - u[front] / nose) ** blunt) ** (1 / blunt)
    back = u > 1 - tail
    w[back] = 1 - (1 - tail_width) * ((u[back] - 1 + tail) / tail) ** 1.7
    return np.vstack([np.stack([w, u], 1), np.stack([-w[::-1], u[::-1]], 1)[1:-1]])


class Builder:
    """Collects shaded geometry by node and material, then writes a GLB."""

    def __init__(self, name, length, game_length, high, materials, turned=False):
        self.name, self.length, self.high = name, length, high
        self.scale = game_length / length
        self.materials = materials
        self.turned = turned
        self.parts = {}
        self.origins = {}
        self.group = None

    def pick(self, low, high):
        return high if self.high else low

    def place(self, points):
        """Metres to game units; surface ships are turned so the bow faces -X."""
        p = (np.asarray(points, float) - [0, 0, self.length / 2]) * self.scale
        return np.stack([p[:, 2], p[:, 1], -p[:, 0]], 1) if self.turned else p

    def add(self, v, f, material, node=None, uv=None, crease=38):
        v = np.asarray(v, float)
        uv = np.zeros((len(v), 2)) if uv is None else uv
        node = node or self.group or "Fittings_" + material
        p, n, t, f, _ = shade(v, f, uv, crease)
        self.parts.setdefault((node, material), []).append((p, n, t, f))

    # Hulls -----------------------------------------------------------------

    def hull(self, body, material="hull", sides=None, rings=None, sections=4, node="HullSection", crease=50, mirror=False):
        """Loft a hull, cut into sections that separate when the vessel breaks up."""
        sides = sides or self.pick(40, 88)
        rings = rings or self.pick(56, 140)
        t = np.linspace(0, 1, rings)
        s = body.start + (body.end - body.start) * (0.45 * t + 0.55 * (1 - np.cos(np.pi * t)) / 2)
        cuts = [self.length * i / sections for i in range(1, sections)]
        s = np.unique(np.concatenate([s, [c for c in cuts if body.start < c < body.end]]))
        bodies = [body]
        if mirror:
            bodies.append(Hull(body.table, -body.offset, body.rounded))
        for part in bodies:
            self._sections(part.rings(s, sides), material, node, sections, crease)

    def _sections(self, ring, material, node, sections, crease):
        """Shade the whole loft first, then split it, so section joints stay invisible."""
        rows, m = ring.shape[:2]
        v, f = skin(ring)
        around = np.concatenate([np.tile(np.arange(m + 1) / m, rows), np.full(2 * (m + 2), 0.5)])
        uv = np.stack([around, v[:, 2] / self.length], 1)
        p, n, t, faces, _ = shade(v, f, uv, crease)
        section = np.clip((p[faces][:, :, 2].mean(1) / self.length * sections).astype(int), 0, sections - 1)
        stations = ring[:, 0, 2]
        for index in range(sections):
            own = faces[section == index]
            if not len(own):
                continue
            name = f"{node}{index}" if sections > 1 else node
            used, inverse = np.unique(own, return_inverse=True)
            self.parts.setdefault((name, material), []).append((p[used], n[used], t[used], inverse.reshape(-1, 3)))
            for edge, facing in ((index, -1), (index + 1, 1)):
                at = self.length * edge / sections
                if not stations[0] + 1e-6 < at < stations[-1] - 1e-6:
                    continue
                loop = ring[np.argmin(np.abs(stations - at))]
                cap = np.vstack([loop.mean(0), loop])
                i = np.arange(m)
                fan = np.stack([np.zeros(m, int), 1 + i, 1 + (i + 1) % m], 1)
                if face_normals(cap, fan)[:, 2].sum() * facing < 0:
                    fan = fan[:, ::-1]
                self.parts[(name, material)].append((cap, np.tile([0.0, 0.0, facing], (m + 1, 1)), np.tile([0.5, at / self.length], (m + 1, 1)), fan))

    def casing(self, rows, material="hull", steps=None, node="HullSection", sections=4):
        """Free-flooding superstructure: (station, deck half-width, foot half-width, deck Y, foot Y)."""
        rows = np.array(rows, float)
        s = np.linspace(rows[0, 0], rows[-1, 0], steps or self.pick(36, 120))
        cuts = [self.length * i / sections for i in range(1, sections)]
        s = np.unique(np.concatenate([s, [c for c in cuts if rows[0, 0] < c < rows[-1, 0]]]))
        deck, foot, top, bottom = (pchip(rows[:, 0], rows[:, i], s) for i in range(1, 5))
        r = np.minimum(0.18, deck * 0.4)
        section = [(foot, bottom), (deck * 0.4 + foot * 0.6, bottom * 0.6 + top * 0.4), (deck, top - r),
                   (deck - r * 0.3, top - r * 0.3), (deck - r, top)]
        ring = np.stack([np.stack([x, y, s], 1) for x, y in section]
                        + [np.stack([-x, y, s], 1) for x, y in reversed(section)], 1)
        self._sections(ring, material, node, sections, 30)
        return lambda at: float(pchip(rows[:, 0], rows[:, 3], at)), lambda at: float(pchip(rows[:, 0], rows[:, 1], at))

    # Sails, fins, and towers -------------------------------------------------

    def sail(self, levels, material="steel", nose=0.3, tail=0.55, tail_width=0.08, round_top=0.0, blunt=2.0, smooth=0, node=None, crease=38):
        """Stack plan sections: (height, leading station, trailing station, half-width)."""
        levels = np.array(levels, float)
        if smooth:
            y = np.linspace(levels[0, 0], levels[-1, 0], self.pick(smooth, smooth * 2))
            levels = np.stack([y] + [pchip(levels[:, 0], levels[:, i], y) for i in (1, 2, 3)], 1)
        if round_top:
            y, z0, z1, w = levels[-1]
            below = [row for row in levels if row[0] < y - round_top - 1e-6]
            frame = np.array([pchip(levels[:, 0], levels[:, i], y - round_top) for i in (1, 2, 3)])
            cap = []
            for a in np.linspace(0, math.pi / 2, self.pick(5, 9)):
                inset = min(round_top, w * 0.9) * (1 - math.cos(a))
                mix = math.sin(a)
                cap.append([y - round_top + round_top * mix, frame[0] + (z0 - frame[0]) * mix + inset,
                            frame[1] + (z1 - frame[1]) * mix - inset, max(frame[2] + (w - frame[2]) * mix - inset, 0.04)])
            levels = np.array(below + cap)
        plan = outline(self.pick(36, 88), nose, tail, tail_width, blunt)
        ring = np.stack([np.stack([plan[:, 0] * w, np.full(len(plan), y), z0 + plan[:, 1] * (z1 - z0)], 1) for y, z0, z1, w in levels])
        v, f = skin(ring)
        self.add(v, f, material, node, crease=crease)

    def fin(self, root, tip, material="steel", nose=0.25, tail=0.75, node=None, mirror=False):
        """Control surface between (x, y, leading station, chord, half-thickness) stations."""
        sides = (1, -1) if mirror else (1,)
        plan = outline(self.pick(20, 44), nose, tail, 0.08)
        for sign in sides:
            a, b = np.array(root, float), np.array(tip, float)
            a[0], b[0] = a[0] * sign, b[0] * sign
            span = b[:2] - a[:2]
            across = np.array([-span[1], span[0]]) / max(np.linalg.norm(span), 1e-9)
            ring = []
            for t, thin in ((0, 1), (0.5, 1), (0.96, 1), (0.985, 0.75), (1.0, 0.25)):
                x, y, z, chord, half = a + (b - a) * t
                ring.append(np.stack([x + across[0] * plan[:, 0] * half * thin, y + across[1] * plan[:, 0] * half * thin,
                                      z + plan[:, 1] * chord], 1))
            v, f = skin(np.array(ring))
            self.add(v, f, material, node)

    def tub(self, y0, y1, z0, z1, half, material="steel", floor=None, nose=0.35, tail=0.35, tail_width=0.6, wall=0.12, overhang=None):
        """Open-topped bulwark: outer wall, rim, inner wall, and platform floor."""
        plan = outline(self.pick(32, 72), nose, tail, tail_width)
        floor = y1 - 1.2 if floor is None else floor
        lower = overhang or (z0, z1, half)

        def loop(y, a, b, w):
            return np.stack([plan[:, 0] * w, np.full(len(plan), y), a + plan[:, 1] * (b - a)], 1)
        ring = [loop(y0, *lower), loop(floor, z0, z1, half), loop(y1, z0, z1, half),
                loop(y1, z0 + wall, z1 - wall, half - wall), loop(floor, z0 + wall, z1 - wall, half - wall)]
        v, f = skin(np.array(ring))
        self.add(v, f, material)

    # Fittings ----------------------------------------------------------------

    def box(self, size, at, material="steel", pitch=0.0, yaw=0.0, roll=0.0, taper=(1.0, 1.0), node=None):
        """Box of (width, height, length); taper scales the top face in width and length."""
        w, h, d = np.array(size, float) / 2
        v = np.array([[x * (taper[0] if y > 0 else 1), y * h, z * (taper[1] if y > 0 else 1)]
                      for y in (-1, 1) for x, z in ((-w, -d), (w, -d), (w, d), (-w, d))])
        f = np.array([[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1], [1, 5, 6], [1, 6, 2],
                      [2, 6, 7], [2, 7, 3], [3, 7, 4], [3, 4, 0]])
        v = v @ rotation(pitch, yaw, roll).T + at
        self.add(v, orient(v, f), material, node, crease=20)

    def pair(self, size, at, material="steel", **turn):
        for sign in (1, -1):
            mirrored = {k: v * (sign if k in ("yaw", "roll") else 1) for k, v in turn.items()}
            self.box(size, (at[0] * sign, at[1], at[2]), material, **mirrored)

    def tube(self, a, b, radius, material="steel", end=None, sides=None, node=None):
        a, b = np.array(a, float), np.array(b, float)
        axis = (b - a) / np.linalg.norm(b - a)
        side = np.cross(axis, [0, 1, 0] if abs(axis[1]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(axis, side)
        t = TAU * np.arange(sides or self.pick(8, 18)) / (sides or self.pick(8, 18))
        circle = np.outer(np.cos(t), side) + np.outer(np.sin(t), up)
        v, f = skin(np.stack([a + circle * radius, b + circle * (radius if end is None else end)]))
        self.add(v, f, material, node)

    def wire(self, points, radius=0.025, material="dark"):
        for a, b in zip(points[:-1], points[1:]):
            self.tube(a, b, radius, material, sides=self.pick(4, 6))

    def lathe(self, profile, origin, axis="z", material="steel", sides=None, node=None, crease=38):
        """Revolve (distance along axis, radius) pairs."""
        n = sides or self.pick(18, 44)
        t = TAU * np.arange(n) / n
        ring = []
        for along, radius in profile:
            c, s, h = np.cos(t) * max(radius, 1e-3), np.sin(t) * max(radius, 1e-3), np.full(n, along)
            ring.append(np.stack({"z": (c, s, h), "y": (c, h, s), "x": (h, c, s)}[axis], 1) + origin)
        v, f = skin(np.array(ring))
        self.add(v, f, material, node, crease=crease)

    def pod(self, at, length, radius, material="steel"):
        """Teardrop fairing centred on `at`."""
        t = np.linspace(0, 1, self.pick(12, 28))
        r = radius * np.where(t < 0.35, np.sqrt(np.maximum(1 - (1 - t / 0.35) ** 2, 0)), 1 - ((np.maximum(t, 0.35) - 0.35) / 0.65) ** 1.9 * 0.93)
        self.lathe(list(zip((t - 0.5) * length, r)), at, "z", material, self.pick(18, 40))

    def duct(self, at, radius, length, material="dark"):
        """Pump-jet shroud with a real opening, tapering aft."""
        profile = [(0, 0.99), (0.08, 1.05), (0.35, 1.07), (0.7, 0.98), (1.0, 0.85), (0.98, 0.82), (0.6, 0.88), (0.2, 0.93), (0, 0.99)]
        n = self.pick(32, 72)
        t = TAU * np.arange(n + 1) / n
        v = np.vstack([np.stack([np.cos(t) * r * radius, np.sin(t) * r * radius, np.full(n + 1, z * length)], 1) for z, r in profile]) + at
        f = grid_faces(len(profile), n + 1)
        self.add(v, orient(v, f), material)

    def ladder(self, x, y0, y1, z, material="light"):
        for i in range(self.pick(4, 9)):
            y = y0 + (y1 - y0) * (i + 0.5) / self.pick(4, 9)
            self.pair((0.05, 0.05, 0.45), (x, y, z), material)

    def railing(self, points, height=1.0, material="light", spacing=2.4):
        """Stanchions and lifelines along a polyline, mirrored to both sides."""
        points = np.array(points, float)
        rungs = self.pick((1.0,), (0.5, 1.0))
        for sign in (1, -1):
            p = points * [sign, 1, 1]
            for a, b in zip(p[:-1], p[1:]):
                count = max(1, int(round(np.linalg.norm(b - a) / self.pick(spacing * 1.5, spacing * 0.8))))
                for i in range(count + 1):
                    q = a + (b - a) * i / count
                    self.tube(q, q + [0, height, 0], 0.03, material, sides=self.pick(4, 6))
                for rung in rungs:
                    self.tube(a + [0, height * rung, 0], b + [0, height * rung, 0], 0.022, material, sides=self.pick(4, 6))

    # Propulsion ----------------------------------------------------------------

    def propeller(self, at, radius, blades, skew=0.5, pitch=1.1, width=0.34, hub=0.18, tandem=0.0, material="bronze", spinner=1.0):
        """Skewed, twisted blades in their own node so the game can spin it."""
        node = "Propeller%d" % len(self.origins)
        self.origins[node] = np.array(at, float)
        rows = [0.0, tandem] if tandem else [0.0]
        h = hub * radius
        self.lathe([(-h * 1.1, h * 0.9), (h * 0.6 + (tandem or 0), h * 0.95), (h * (1.3 + spinner) + (tandem or 0), h * 0.45), (h * (1.7 + spinner) + (tandem or 0), 0.0)],
                   (0, 0, 0), "z", material, node=node)
        span = np.linspace(hub * 0.8, 1.0, self.pick(6, 12))
        plan = outline(self.pick(10, 20), 0.4, 0.6, 0.1)
        for row, shift in enumerate(rows):
            for blade in range(blades):
                base = TAU * (blade + 0.5 * row) / blades
                ring = []
                for r in span:
                    q = (r - hub) / (1 - hub)
                    chord = 2 * width * radius * max(math.sqrt(max(1 - abs(2 * max(q, 0) - 0.95) ** 2.4 * 0.95, 0.02)), 0.16)
                    beta = math.atan(pitch / (TAU * max(r, 0.2)) * 2)
                    lean = skew * max(q, 0) ** 1.6
                    c = (plan[:, 1] - 0.5) * chord
                    thick = plan[:, 0] * chord * (0.09 - 0.05 * max(q, 0))
                    around = c * math.cos(beta) - thick * math.sin(beta)
                    along = c * math.sin(beta) + thick * math.cos(beta)
                    angle = base + lean + around / (radius * r)
                    ring.append(np.stack([np.cos(angle) * r * radius, np.sin(angle) * r * radius, along + shift], 1))
                v, f = skin(np.array(ring))
                self.add(v, f, material, node, crease=60)

    # Output --------------------------------------------------------------------

    def write(self, path):
        blob, views, accessors, meshes, nodes = bytearray(), [], [], [], []
        used = sorted({key[1] for key in self.parts})
        materials = []
        for name in used:
            color, glow = self.materials[name] if isinstance(self.materials[name], tuple) else (self.materials[name], None)
            entry = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": linear(color) + [1.0], "metallicFactor": 0.3, "roughnessFactor": 0.7}}
            if glow:
                entry["emissiveFactor"] = linear(glow)
            materials.append(entry)

        def store(array, kind, component, target, bounds=False):
            while len(blob) % 4:
                blob.append(0)
            view = {"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target}
            if target == 34962:
                view["byteStride"] = array.strides[0]
            views.append(view)
            blob.extend(array.tobytes())
            entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(array.reshape(-1)) if kind == "SCALAR" else len(array), "type": kind}
            if component in (5120, 5123) and target == 34962:
                entry["normalized"] = True
            if bounds:
                entry["min"], entry["max"] = array.min(0).tolist(), array.max(0).tolist()
            accessors.append(entry)
            return len(accessors) - 1

        total = 0
        # Hull sections come first: the game and its tests rely on that order.
        for node, material in sorted(self.parts, key=lambda k: (not k[0].startswith("Hull"), k)):
            chunks = self.parts[(node, material)]
            p = np.vstack([c[0] for c in chunks])
            n = np.vstack([c[1] for c in chunks])
            uv = np.vstack([c[2] for c in chunks])
            sizes = np.cumsum([0] + [len(c[0]) for c in chunks])
            f = np.vstack([c[3] + sizes[i] for i, c in enumerate(chunks)])
            entry = {"name": node, "mesh": len(meshes)}
            if node in self.origins:
                p = p * self.scale
                entry["translation"] = self.place([self.origins[node]])[0].tolist()
                p = np.stack([p[:, 2], p[:, 1], -p[:, 0]], 1) if self.turned else p
            else:
                p = self.place(p)
            n = np.stack([n[:, 2], n[:, 1], -n[:, 0]], 1) if self.turned else n
            attributes = {"POSITION": store(p.astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": store(np.pad(np.round(n * 127).astype("i1"), ((0, 0), (0, 1))), "VEC3", 5120, 34962)}
            if node.startswith("Hull"):
                attributes["TEXCOORD_0"] = store(np.round(np.clip(uv, 0, 1) * 65535).astype("<u2"), "VEC2", 5123, 34962)
            wide = len(p) > 65535
            indices = store(f.astype("<u4" if wide else "<u2").reshape(-1), "SCALAR", 5125 if wide else 5123, 34963)
            meshes.append({"name": node, "primitives": [{"attributes": attributes, "indices": indices, "material": used.index(material)}]})
            nodes.append(entry)
            total += len(p)
        document = {"asset": {"version": "2.0", "generator": "SSN989 tools/ship_models"}, "scene": 0,
                    # Godot 4.4 reads byte normals but rejects files that list the extension as required.
                    "extensionsUsed": ["KHR_mesh_quantization"],
                    "scenes": [{"name": self.name, "nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
                    "materials": materials, "accessors": accessors, "bufferViews": views}
        while len(blob) % 4:
            blob.append(0)
        document["buffers"] = [{"byteLength": len(blob)}]
        text = json.dumps(document, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as out:
            out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
            out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
            out.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
        return total


def rotation(pitch, yaw, roll):
    cx, sx, cy, sy, cz, sz = (g(math.radians(a)) for a in (pitch, yaw, roll) for g in (math.cos, math.sin))
    return (np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
            @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]))


def linear(color):
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
