#!/usr/bin/env python3
"""Compose every twig, flower and frond leaf by leaf into one 2K atlas.
foliage_a.png: albedo + coverage. foliage_b.png: normal XY, thickness, depth AO.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
ROOT = Path(__file__).resolve().parents[2]; OUT = ROOT / 'assets/nacre'
C, SS = 512, 2; P = C * SS
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])**2.2   # work in linear

class Cell:
    def __init__(s, seed):
        s.a = np.zeros((P, P, 4)); s.n = np.zeros((P, P, 2)); s.t = np.zeros((P, P)); s.o = np.zeros((P, P)); s.r = np.random.default_rng(seed)
    def stamp(s, x, y, ang, length, width, col, back=None, shape='lance', depth=1.0, thick=.5, tilt=None, rib=.35):
        """One leaf: x,y in 0..1 (y up), ang radians, blade runs from the anchor."""
        L, W = length * P, width * P; cx, cy = x * P, (1 - y) * P
        ca, sa = np.cos(ang), -np.sin(ang); R = L + W + 2
        x0, x1 = int(max(cx - R, 0)), int(min(cx + R, P)); y0, y1 = int(max(cy - R, 0)), int(min(cy + R, P))
        if x1 <= x0 or y1 <= y0: return
        yy, xx = np.mgrid[y0:y1, x0:x1] + .5; dx, dy = xx - cx, yy - cy
        t = (dx * ca + dy * sa) / L; q = (-dx * sa + dy * ca) / W
        tc = np.clip(t, 0, 1)
        if shape == 'lance': half = np.sin(np.pi * tc**.8)**.85
        elif shape == 'oval': half = np.sqrt(np.clip(1 - (2 * tc - 1)**2, 0, 1))
        elif shape == 'needle': half = np.where(tc > .9, (1 - tc) * 10, 1.0)
        elif shape == 'petal': half = np.sqrt(np.clip(tc, 0, 1)) * np.sqrt(np.clip(1.02 - tc**6, 0, 1))
        elif shape == 'stem': half = 1 - tc * .45
        elif shape == 'lobe': half = np.sin(np.pi * tc**.6)**.7 * (1 + .34 * np.cos(tc * 15))
        m = np.clip((half - np.abs(q)) * W * .9, 0, 1) * (t >= 0) * (t <= 1)
        if m.max() <= 0: return
        tilt = s.r.uniform(-.5, .5) if tilt is None else tilt
        shade = .80 + .28 * tc - rib * np.exp(-(q / .10)**2) * .35 + .12 * np.where(q > 0, 1, -1) * tilt + s.r.uniform(-.09, .09)
        c = col[None, None] * shade[..., None]
        if back is not None: c = c * (1 - (q > .1)[..., None] * .5) + back * (q > .1)[..., None] * .5
        c = c * (.45 + .55 * depth)
        nq = np.clip(q * .75 + tilt * .6, -.9, .9); nt = (tc - .5) * .5
        nx, ny = nt * ca - nq * sa, -(nt * sa + nq * ca)
        view = (slice(y0, y1), slice(x0, x1)); k = m[..., None]
        s.a[view][..., :3] = s.a[view][..., :3] * (1 - k) + np.clip(c, 0, 1) * k
        s.a[view][..., 3] = np.maximum(s.a[view][..., 3], m)
        s.n[view] = s.n[view] * (1 - k) + np.stack([nx, ny], -1) * k
        s.t[view] = s.t[view] * (1 - m) + thick * m; s.o[view] = s.o[view] * (1 - m) + depth * m
    def curve(s, x, y, ang, length, bend, width, col, steps=14):
        pts = [(x, y, ang)]
        for i in range(steps):
            s.stamp(x, y, ang, length / steps * 1.25, width * (1 - .6 * i / steps), col, shape='needle', depth=.8, thick=.1, tilt=0, rib=0)
            x += np.cos(ang) * length / steps; y += np.sin(ang) * length / steps; ang += bend / steps; pts.append((x, y, ang))
        return pts

def pick(r, cols): return cols[r.integers(len(cols))] * r.uniform(.82, 1.15)
bark, green = rgb('5f5240'), rgb('55652c')

def olive(seed):
    c = Cell(seed); r = c.r; tops = [rgb('6d7f4a'), rgb('7f9060'), rgb('5c7040'), rgb('8b9a70')]; silver = rgb('b4bfa4')
    stems = [c.curve(.5, .02, np.pi / 2 + r.uniform(-.1, .1), .90, r.uniform(-.25, .25), .008, bark)]
    for k in range(6):
        p = stems[0][2 + k * 2]; side = 1 if k % 2 else -1
        stems.append(c.curve(p[0], p[1], p[2] + side * r.uniform(.55, .9), r.uniform(.26, .42), -side * .4, .005, bark))
    todo = [(p, d) for d in (.45, .72, 1.0) for st in stems for p in st[2:]]
    for (x, y, a), d in todo:
        for side in (-1, 1):
            if r.random() < .24: continue
            pale = r.random() < .28
            c.stamp(x, y, a + side * r.uniform(.35, 1.0), r.uniform(.085, .135), r.uniform(.0085, .0125), silver * r.uniform(.8, 1) if pale else pick(r, tops), None, 'lance', d, .55)
    if seed % 2:
        for _ in range(9):
            st = stems[r.integers(1, 7)]; p = st[r.integers(4, 13)]
            c.stamp(p[0], p[1] - .02, -np.pi / 2 + r.uniform(-.3, .3), .034, .011, rgb('3b3a2c') if r.random() < .5 else rgb('7a7f3a'), None, 'oval', 1, .1, 0, 0)
    return c

def cypress(seed):
    c = Cell(seed); r = c.r; cols = [rgb('2f4427'), rgb('3b5230'), rgb('48603a'), rgb('293a22')]
    for d in (.35, .65, 1.0):
        for k in range(26):
            y = .02 + .80 * (k / 26); spread = .30 * np.sin(np.pi * min(1, .25 + y))**.8
            for side in (-1, 1):
                a = np.pi / 2 - side * r.uniform(.15, .75); L = r.uniform(.12, .22) * (1.1 - .5 * y); x = .5 + side * r.uniform(0, spread * .45)
                col = pick(r, cols) * (.7 + .6 * d)
                for j in range(9):
                    t = j / 9; px, py = x + np.cos(a) * L * t, y + np.sin(a) * L * t
                    for q in (-1, 1): c.stamp(px, py, a + q * .5, .030 * (1.2 - t * .5), .0062, col * (.85 + .4 * t), None, 'lance', d, .25, 0, .1)
    return c

def pine(seed):
    c = Cell(seed); r = c.r; cols = [rgb('43582a'), rgb('566b33'), rgb('36491f'), rgb('6b7d3e')]
    centers = [(.5, .42, 1.0)] + [(.5 + .27 * np.cos(a), .46 + .24 * np.sin(a), .8) for a in np.linspace(0, 2 * np.pi, 7)[:-1] + seed]
    c.curve(.5, .0, np.pi / 2, .42, .1, .012, bark)
    for d in (.35, .7, 1.0):
        for cx, cy, w in centers:
            for _ in range(74):
                a = r.uniform(-.35, np.pi + .35); c.stamp(cx + r.uniform(-.03, .03), cy + r.uniform(-.04, .04), a, r.uniform(.13, .22) * w, .0022, pick(r, cols) * (.75 + .4 * d), None, 'needle', d, .4, 0, 0)
    return c

def mastic(seed):
    c = Cell(seed); r = c.r; cols = [rgb('41602c'), rgb('527538'), rgb('6c8a45'), rgb('34501f')]
    for d in (.35, .65, 1.0):
        for k in range(15):
            a0 = r.uniform(.25, np.pi - .25); st = c.curve(.5 + r.uniform(-.06, .06), .02, a0, r.uniform(.45, .85) * (1 if d < 1 else .9), r.uniform(-.5, .5), .006, bark)
            for (x, y, a) in st[3:]:
                for side in (-1, 1): c.stamp(x, y, a + side * r.uniform(.5, 1.0), r.uniform(.055, .085), r.uniform(.013, .019), pick(r, cols), None, 'oval', d, .5)
    return c

def rosemary(seed, bloom=None):
    c = Cell(seed); r = c.r; cols = [rgb('5b6d4a'), rgb('6e8059'), rgb('48593a')]
    for d in (.4, .7, 1.0):
        for k in range(13):
            st = c.curve(.5 + r.uniform(-.24, .24), .0, np.pi / 2 + r.uniform(-.32, .32), r.uniform(.5, .88), r.uniform(-.3, .3), .005, bark, 20)
            for i, (x, y, a) in enumerate(st[1:]):
                for side in (-1, 1): c.stamp(x, y, a + side * r.uniform(.45, .95), r.uniform(.045, .07) * (1.1 - i / 40), .0042, pick(r, cols), None, 'needle', d, .4, 0, .1)
                if bloom is not None and i > 13:
                    for _ in range(3): c.stamp(x + r.uniform(-.012, .012), y, a + r.uniform(-1.4, 1.4), .022, .008, pick(r, bloom), None, 'oval', d, .7)
    return c

def flowers(seed, kind):
    c = Cell(seed); r = c.r; leaf = [rgb('5a6f35'), rgb('70853f'), rgb('46592a')]
    for _ in range(46): c.stamp(r.uniform(.12, .88), .0, np.pi / 2 + r.uniform(-.6, .6), r.uniform(.15, .42), .0065, pick(r, leaf), None, 'lance', r.uniform(.4, .9), .6)
    for k in range(9 if kind == 'daisy' else 7):
        x = r.uniform(.2, .8); st = c.curve(x, 0, np.pi / 2 + (x - .5) * .5, r.uniform(.45, .82), r.uniform(-.3, .3), .0042, pick(r, leaf)); X, Y, A = st[-1]
        if kind == 'daisy':
            sq = r.uniform(.5, .95)
            for i in range(17): a = i / 17 * 2 * np.pi; c.stamp(X, Y, a, .058 * np.hypot(np.cos(a), sq * np.sin(a)), .0095, rgb('f3efe2'), None, 'petal', 1, .8, 0, .2)
            c.stamp(X - .015, Y, 0, .030, .015, rgb('e0a92b'), None, 'oval', 1, .2, 0, 0)
        else:
            for ring in ((.085, 5, .055), (.07, 4, .05)):
                off = r.uniform(0, 6)
                for i in range(ring[1]): a = off + i / ring[1] * 2 * np.pi; c.stamp(X, Y + .01, a, ring[0] * (1 - .25 * abs(np.sin(a))), ring[2] * .72, pick(r, [rgb('d3331c'), rgb('e2472a'), rgb('b92414')]), None, 'petal', 1, .85, None, .15)
            c.stamp(X - .012, Y + .01, 0, .024, .012, rgb('1d1712'), None, 'oval', 1, .1, 0, 0)
    return c

def seedheads(seed):
    c = Cell(seed); r = c.r; cols = [rgb('b79c5e'), rgb('c9b27a'), rgb('a08a50'), rgb('8b8a4c')]
    for _ in range(60): c.stamp(r.uniform(.25, .75), 0, np.pi / 2 + r.uniform(-.55, .55), r.uniform(.25, .6), .0045, pick(r, cols), None, 'lance', r.uniform(.4, .9), .6)
    for _ in range(15):
        st = c.curve(r.uniform(.3, .7), 0, np.pi / 2 + r.uniform(-.3, .3), r.uniform(.6, .86), r.uniform(-.7, .7), .003, pick(r, cols), 24)
        for i, (x, y, a) in enumerate(st[15:]):
            for side in (-1, 1): c.stamp(x, y, a + side * .35, .042, .0055, pick(r, cols) * 1.1, None, 'lance', 1, .7)
    return c

def ivy(seed, bloom=None):
    c = Cell(seed); r = c.r; cols = [rgb('38562a'), rgb('4b6c36'), rgb('5f7f42'), rgb('2c4420')]
    for d in (.35, .65, 1.0):
        for _ in range(52 if bloom is None else 34):
            x, y = r.uniform(.10, .90), r.uniform(.10, .90)
            if np.hypot(x - .5, y - .5) > .43 * r.uniform(.8, 1.05): continue
            a = r.uniform(-2.6, -.5)
            for off, sc in ((-.75, .7), (.75, .7), (0, 1)): c.stamp(x, y, a + off, .088 * sc, .024 * sc, pick(r, cols), None, 'lobe', d, .5)
        if bloom is not None:
            for _ in range(62):
                x, y = r.uniform(.12, .88), r.uniform(.12, .88)
                if np.hypot(x - .5, y - .5) > .40: continue
                a = r.uniform(0, 6.3); col = pick(r, bloom)
                for i in range(3): c.stamp(x, y, a + i * 2.09, .05, .021, col, None, 'oval', d, .85)
    return c

def fern(seed):
    c = Cell(seed); r = c.r; cols = [rgb('4f7a3a'), rgb('6a9448'), rgb('3f642e')]
    for d in (.5, 1.0):
        for k in range(7):
            st = c.curve(.5, .02, np.pi / 2 + (k - 3) * .33 + r.uniform(-.1, .1), r.uniform(.6, .85), (3 - k) * -.22, .005, cols[2], 26)
            for i, (x, y, a) in enumerate(st[3:]):
                L = .10 * np.sin(np.pi * (i + 3) / 27)**.7
                for side in (-1, 1): c.stamp(x, y, a + side * 1.05, L, .011, pick(r, cols), None, 'lance', d, .6)
    return c

mag = [rgb('c2347b'), rgb('d9508f'), rgb('a82a69')]
JOBS = [(olive, 1), (olive, 2), (cypress, 3), (cypress, 4), (pine, 5), (pine, 6), (mastic, 7), (rosemary, 8), (flowers, 9, 'poppy'), (flowers, 10, 'daisy'),
        (rosemary, 11, [rgb('7d6cb8'), rgb('9a86cf'), rgb('6857a3')]), (seedheads, 12), (ivy, 13), (ivy, 14, mag), (fern, 15), (rosemary, 16, [rgb('e3b52c'), rgb('f0cb48')])]
def run(job):
    c = job[0](*job[1:]); a = c.a; m = a[..., 3] > .5
    idx = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][idx[0], idx[1]]; n = c.n[idx[0], idx[1]]; t = c.t[idx[0], idx[1]]; o = c.o[idx[0], idx[1]]
    edge = 10; a[:edge, :, 3] = a[-2:, :, 3] = 0; a[:, :edge, 3] = a[:, -edge:, 3] = 0
    b = np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, t, .35 + .65 * o], -1)
    down = lambda q: q.reshape(C, SS, C, SS, 4).mean((1, 3))
    a = down(a); b = down(b); a[..., :3] = np.clip(a[..., :3], 0, 1)**(1 / 2.2)
    return a, b
if __name__ == '__main__':
    from multiprocessing import Pool
    A = np.zeros((C * 4, C * 4, 4)); B = A.copy()
    with Pool(8) as pool:
        for i, (a, b) in enumerate(pool.imap(run, JOBS)):
            y, x = i // 4 * C, i % 4 * C; A[y:y + C, x:x + C] = a; B[y:y + C, x:x + C] = b
    Image.fromarray((np.clip(A, 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT / 'foliage_a.png')
    Image.fromarray((np.clip(B, 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT / 'foliage_b.png')
    bg = np.array([.62, .70, .78]); prev = A[..., :3] * A[..., 3:] + bg * (1 - A[..., 3:])
    Image.fromarray((prev * 255).astype(np.uint8)).resize((1400, 1400), Image.LANCZOS).save(ROOT / '.build/forge/foliage.jpg')
