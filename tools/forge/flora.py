#!/usr/bin/env python3
"""Grow Nacre's planting: space-colonised olives and umbrella pines, cypress
spires, maquis shrubs, wildflowers and grass tufts, each with authored LODs.
Vertex colour: R depth occlusion, G wind flex, B per-card phase, A leaf mask."""
import sys
from multiprocessing import Pool
import numpy as np
import meshio
UP = np.array([0., 1, 0])
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

class Mesh:
    def __init__(s): s.p, s.n, s.u, s.c, s.i, s.k = [], [], [], [], [], 0
    def add(s, p, n, u, c, i):
        s.p.append(p); s.n.append(n); s.u.append(u); s.c.append(c); s.i.append(np.asarray(i) + s.k); s.k += len(p)
    def surface(s, mat):
        if not s.p: return dict(mat=mat, pos=np.zeros((0, 3)), nrm=np.zeros((0, 3)), idx=np.zeros(0, int))
        return dict(mat=mat, pos=np.concatenate(s.p), nrm=np.concatenate(s.n), uv=np.concatenate(s.u), col=np.concatenate(s.c), idx=np.concatenate(s.i))

def tube(m, pts, radii, sides, flex0, flex1, rng, gnarl=0.0):
    pts = np.asarray(pts); n = len(pts); d = unit(np.gradient(pts, axis=0)); a = unit(np.cross(d[0], [.31, .2, .93])); rows, norms, uvs = [], [], []
    v = 0.0; ph = rng.uniform(0, 6, 3)
    for k in range(n):
        a = unit(a - d[k] * (a @ d[k])); b = np.cross(d[k], a); t = np.linspace(0, 2 * np.pi, sides + 1)
        lump = 1 + gnarl * (np.sin(t * 3 + ph[0] + v * .9) * .5 + np.sin(t * 5 + ph[1] - v * 1.7) * .3 + np.sin(t * 2 + v * 2.3) * .3)
        ring = (np.cos(t)[:, None] * a + np.sin(t)[:, None] * b); rows.append(pts[k] + ring * (radii[k] * lump)[:, None]); norms.append(ring)
        if k: v += np.linalg.norm(pts[k] - pts[k - 1])
        uvs.append(np.stack([np.linspace(0, max(1, round(radii[0] * 6)), sides + 1), np.full(sides + 1, v)], -1))
    s1 = sides + 1; idx = []
    for k in range(n - 1):
        for j in range(sides): q = k * s1 + j; idx += [q, q + 1, q + s1, q + 1, q + s1 + 1, q + s1]
    f = np.repeat(np.linspace(flex0, flex1, n), s1); c = np.stack([np.ones_like(f), f, np.zeros_like(f), np.zeros_like(f)], -1)
    m.add(np.concatenate(rows), np.concatenate(norms), np.concatenate(uvs), c, idx)

def card(m, at, along, face, w, h, cell, normal, ao, flex, phase, cup=.12, rows=2, anchor=.02):
    along, side = unit(along), unit(np.cross(along, face)); out = np.cross(side, along); x, y = cell % 4, cell // 4; p, n, u, c = [], [], [], []
    for r in range(rows + 1):
        t = r / rows
        for q in (-.5, .5):
            p.append(at + along * h * (t - anchor) + side * w * q - out * cup * h * (t * t)); n.append(unit(normal + side * q * .5 + along * .15))
            u.append([(x + .012 + .976 * (q + .5)) / 4, (y + .988 - .976 * t) / 4]); c.append([ao * (.72 + .28 * t), flex + .25 * t, phase, 1])
    i = []
    for r in range(rows): k = r * 2; i += [k, k + 2, k + 1, k + 1, k + 2, k + 3]
    m.add(np.array(p), np.array(n), np.array(u), np.array(c), i)

def colonise(rng, trunk, attract, step, influence, kill, iters=90):
    pts = [np.array(p, float) for p in trunk]; par = [-1] + list(range(len(trunk) - 1)); A = attract.copy()
    for _ in range(iters):
        if len(A) == 0: break
        P = np.array(pts); d = np.linalg.norm(A[:, None] - P[None], axis=-1); near = d.argmin(1); dist = d.min(1); grow = {}
        for a in np.nonzero(dist < influence)[0]: grow.setdefault(near[a], []).append(unit(A[a] - P[near[a]]))
        if not grow: influence *= 1.4; continue
        for k, dirs in grow.items():
            v = unit(np.mean(dirs, 0) + rng.normal(0, .16, 3) + UP * .05); q = pts[k] + v * step
            if np.min(np.linalg.norm(np.array(pts) - q, axis=-1)) < step * .35: continue
            pts.append(q); par.append(k)
        P = np.array(pts); A = A[np.min(np.linalg.norm(A[:, None] - P[None], axis=-1), 1) > kill]
    return np.array(pts), np.array(par)

def branches(pts, par, tip, power, trunk_r):
    n = len(pts); kids = [[] for _ in range(n)]
    for i in range(1, n): kids[par[i]].append(i)
    r = np.zeros(n)
    for i in range(n - 1, -1, -1): r[i] = tip if not kids[i] else sum(r[k]**power for k in kids[i])**(1 / power)
    r = r * (trunk_r / r[0])**np.clip((r - tip) / (r[0] - tip), 0, 1); chains = []; stack = [0]
    while stack:
        i = stack.pop(); ch = [i] if par[i] < 0 else [par[i], i]
        while kids[ch[-1]]:
            order = sorted(kids[ch[-1]], key=lambda k: -r[k]); stack += order[1:]; ch.append(order[0])
        chains.append(ch)
    return r, chains, kids

def tree(name, seed, crown, trunk, trunk_r, cells, card_size, attract_n, step, gnarl, per_tip, up_bias, tip=.012):
    rng = np.random.default_rng(seed); lobes = np.array(crown, float)
    pts = []
    while len(pts) < attract_n:
        l = lobes[rng.integers(len(lobes))]; q = unit(rng.normal(size=3)) * rng.random()**(1 / 2.2); pts.append(l[:3] + q * l[3:])
    P, par = colonise(rng, trunk, np.array(pts), step, step * 9, step * 1.9); r, chains, kids = branches(P, par, tip, 2.25, trunk_r)
    def inside(q): return np.min(np.linalg.norm((q - lobes[:, :3]) / lobes[:, 3:], axis=-1))
    top = P[:, 1].max(); spots = [i for i in range(len(P)) if r[i] < tip * 3.4]
    ctr = lobes[:, :3].mean(0) - UP * lobes[:, 4].mean() * .5; cards = []
    for i in spots:
        for _ in range(per_tip):
            d = unit(P[i] - P[par[i]]); dirv = unit(d * .7 + unit(P[i] - ctr) * .6 + rng.normal(0, .5, 3) + UP * up_bias)
            cards.append((P[i] + rng.normal(0, step * .3, 3), dirv, rng.normal(size=3), rng.integers(len(cells)), rng.uniform(.8, 1.2), rng.random()))
    order = rng.permutation(len(cards)); tris = []
    for lod, (frac, grow, sides, thin) in enumerate(((1, 1, 1.0, 0), (.36, 1.55, .6, tip * 1.9), (.10, 2.75, .4, tip * 4.5))):
        wood, leaf = Mesh(), Mesh()
        for ch in chains:
            use = [k for k in ch if r[k] >= thin or k == ch[0]]
            if len(use) < 2: continue
            if lod: use = use[::2] if (len(use) % 2) else use[:-1:2] + [use[-1]]
            if len(use) < 2: continue
            rad = r[use].copy(); rad[0] = min(rad[0], rad[1] * 1.25) if ch[0] != 0 else rad[0]
            if ch[0] == 0: rad = rad * (1 + .5 * np.exp(-np.arange(len(use)) * 1.3))
            sd = int(np.clip(rad[1] * 60, 4, 14) * sides); q = P[use]
            if ch[0] == 0: q = q.copy(); q[0] -= UP * .25
            tube(wood, q, rad, max(sd, 3), .0 if ch[0] == 0 else .12, .45, rng, gnarl if rad[1] > tip * 6 else 0)
        for k in order[:max(int(len(cards) * frac), 12)]:
            at, d, f, c, s, ph = cards[k]; e = inside(at); w, h = card_size
            nrm = unit(unit(at - ctr) + UP * .35); ao = np.clip(.30 + .72 * np.clip(e, 0, 1.15)**1.6, .28, 1) * (.72 + .28 * np.clip((at[1] - lobes[:, 1].min()) / max(top - lobes[:, 1].min(), .1), 0, 1))
            card(leaf, at, d, f, w * s * grow, h * s * grow, cells[c], nrm, ao, .5, ph, rows=2 if lod == 0 else 1)
        tris.append(meshio.write('%s_lod%d' % (name, lod), [wood.surface('bark'), leaf.surface('foliage')]))
    return name, tris

def cypress(name, seed, height, girth):
    rng = np.random.default_rng(seed); cards = []; N = int(height * 95)
    for k in range(N):
        t = (k + rng.random()) / N; y = .35 + (height - .8) * t; R = girth * np.sin(np.pi * np.clip(t * .93 + .07, 0, 1))**.62 * (1 - .32 * t) * (1 + .14 * np.sin(k * .37 + seed) + .10 * np.sin(y * 3.1))
        a = k * 2.39996; e = rng.choice([1.0, .9, .55], p=[.55, .27, .18]); o = np.array([np.cos(a), 0, np.sin(a)])
        cards.append((o * R * e * .82 + UP * y, unit(UP * 1.0 + o * rng.uniform(.12, .42) + rng.normal(0, .10, 3)), o + rng.normal(0, .35, 3), 2 + rng.integers(2), rng.uniform(.8, 1.25), rng.random(), e, o))
    order = rng.permutation(N); tris = []
    for lod, (frac, grow) in enumerate(((1, 1), (.38, 1.5), (.13, 2.35))):
        wood, leaf = Mesh(), Mesh(); ys = np.linspace(-.25, height * .7, 6 if lod == 0 else 3)
        tube(wood, np.stack([np.sin(ys) * .03, ys, np.cos(ys * 1.3) * .03], -1), np.linspace(.17, .05, len(ys)) * (height / 8), 9 if lod == 0 else 4, 0, .3, rng, .12)
        for i in order[:int(N * frac)]:
            at, d, f, c, s, ph, e, o = cards[i]; card(leaf, at, d, f, .62 * s * grow, .82 * s * grow, c, unit(o + UP * .25), .34 + .66 * e**2, .25 + .5 * at[1] / height, ph, cup=-.05, rows=1)
        tris.append(meshio.write('%s_lod%d' % (name, lod), [wood.surface('bark'), leaf.surface('foliage')]))
    return name, tris

def shrub(name, seed, cell, count, size, spread):
    rng = np.random.default_rng(seed); tris = []
    items = [(i * 2.39996 + rng.uniform(-.3, .3), rng.random()**.6, rng.uniform(.78, 1.15), rng.random()) for i in range(count)]
    for lod, (n, g) in enumerate(((count, 1), (max(count // 3, 3), 1.25))):
        leaf = Mesh()
        for a, rr, s, ph in items[:n]:
            o = np.array([np.cos(a), 0, np.sin(a)]); at = o * rr * spread * .42 - UP * .05
            card(leaf, at, unit(UP + o * rr * .85), o, size[0] * s * g, size[1] * s * (1.12 - .3 * rr) * g, cell, unit(o * rr + UP * .9), .55 + .45 * rr, .25, ph, cup=.18, rows=2 if lod == 0 else 1)
        tris.append(meshio.write('%s_lod%d' % (name, lod), [leaf.surface('foliage')]))
    return name, tris

def vine(name, seed, cell, count, w, h):
    rng = np.random.default_rng(seed); tris = []; items = []
    for i in range(count):
        t = rng.random()**.8; x = (rng.normal(0, .16) + .22 * np.sin(t * 7 + seed)) * w * (.5 + t); items.append((x, t * h, rng.uniform(.04, .16), rng.uniform(.75, 1.2), rng.uniform(-.8, .8), rng.random()))
    for lod, (n, g) in enumerate(((count, 1), (count // 3, 1.6))):
        leaf = Mesh()
        for x, y, z, s, roll, ph in items[:n]: card(leaf, np.array([x, y, z]), np.array([np.sin(roll), np.cos(roll), .12]), np.array([0, 0, 1.]), .72 * s * g, .72 * s * g, cell, unit(np.array([x * .3, .25, 1.])), rng.uniform(.62, 1), .10, ph, cup=-.10, rows=1, anchor=.5)
        tris.append(meshio.write('%s_lod%d' % (name, lod), [leaf.surface('foliage')]))
    return name, tris

def tuft(name, seed, blades, segs, width, spread):
    rng = np.random.default_rng(seed); m = Mesh()
    for b in range(blades):
        a = b * 2.39996 + rng.uniform(-.4, .4); r = spread * rng.random()**.5; o = np.array([np.cos(a), 0, np.sin(a)]); at = o * r - UP * .03
        h = rng.uniform(.62, 1.0) * (1.05 - .3 * r / spread); lean = rng.uniform(.12, .5); side = unit(np.cross(UP, unit(o + rng.normal(0, .5, 3) * [1, 0, 1]))); w = width * rng.uniform(.7, 1.25)
        p, n, u, c = [], [], [], []; ph = rng.random()
        for k in range(segs + 1):
            t = k / segs; mid = at + UP * h * t * (1 - .18 * lean * t) + o * lean * h * t * t; ww = w * (1 - t)**.65 if k < segs else 0
            up = unit(UP * .8 + o * .35); quads = (-1, 1) if k < segs else (0,)
            for q in quads: p.append(mid + side * ww * .5 * q); n.append(unit(up + side * q * .45)); u.append([q * .5 + .5, t]); c.append([.30 + .70 * t, t * t, ph, 1])
        i = []
        for k in range(segs - 1): q = k * 2; i += [q, q + 2, q + 1, q + 1, q + 2, q + 3]
        q = (segs - 1) * 2; i += [q, q + 2, q + 1]; m.add(np.array(p), np.array(n), np.array(u), np.array(c), i)
    return name, [meshio.write(name, [m.surface('grass')])]

def go(j): return j[0](*j[1:])
O = [(0, 2.95, 0, 1.7, .95, 1.6), (1.05, 2.55, .3, 1.25, .8, 1.1), (-.95, 2.75, -.5, 1.2, .85, 1.15), (.1, 3.5, -.2, 1.1, .7, 1.1), (-.3, 2.5, 1.1, 1.1, .7, 1.0)]
P = [(0, 7.2, 0, 3.9, .80, 3.8), (2.1, 6.9, 1.0, 1.9, .6, 1.8), (-2.2, 7.0, -.8, 1.9, .65, 1.9), (.2, 7.7, -.2, 2.6, .75, 2.6)]
JOBS = [
    (tree, 'olive_a', 11, O, [(0, 0, 0), (.06, .4, .03), (-.04, .8, .10), (.08, 1.15, .02)], .23, [0, 1], (.50, .62), 620, .20, .22, 2, .10),
    (tree, 'olive_b', 23, [(l[0] * -1.1 + .25, l[1] - .2, l[2] * 1.1, *l[3:]) for l in O], [(0, 0, 0), (-.14, .35, .05), (-.02, .75, -.14), (.2, 1.05, -.1)], .26, [1, 0], (.50, .62), 560, .20, .26, 2, .05),
    (tree, 'pine_a', 31, P, [(0, 0, 0), (.05, 1, .04), (.18, 2.2, .0), (.22, 3.4, -.12), (.10, 4.6, -.1), (0, 5.6, 0)], .20, [4, 5], (1.15, .95), 760, .36, .07, 3, .55, .02),
    (tree, 'pine_b', 37, [(l[0] * .85 + .9, l[1] - 1.4, l[2] * -.9, *l[3:]) for l in P], [(0, 0, 0), (.16, .9, 0), (.42, 1.9, .06), (.70, 2.9, .05), (.85, 4.0, 0)], .18, [5, 4], (1.15, .95), 680, .36, .07, 3, .55, .02),
    (cypress, 'cypress_a', 41, 9.2, .92), (cypress, 'cypress_b', 43, 7.0, .80),
    (shrub, 'mastic', 51, 6, 13, (1.15, .95), 1.0), (shrub, 'rosemary', 52, 7, 9, (.95, .82), .7), (shrub, 'lavender', 53, 10, 9, (.80, .78), .7), (shrub, 'broom', 54, 15, 10, (1.15, 1.25), .8),
    (shrub, 'fern', 55, 14, 6, (.85, .62), .3), (shrub, 'poppy', 56, 8, 4, (.62, .60), .5), (shrub, 'daisy', 57, 9, 4, (.55, .50), .5), (shrub, 'seedgrass', 58, 11, 5, (.75, .85), .4),
    (vine, 'ivy', 71, 12, 46, 1.9, 3.0), (vine, 'bougainvillea', 72, 13, 58, 2.3, 3.1),
    (tuft, 'grass_near', 61, 15, 3, .026, .27), (tuft, 'grass_mid', 62, 7, 2, .055, .29), (tuft, 'grass_far', 63, 4, 1, .115, .30)]
if __name__ == '__main__':
    with Pool(8) as pool:
        for n, t in pool.imap_unordered(go, JOBS): print(n, t)
