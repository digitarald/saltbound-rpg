"""Nacre's built world. Every asset is authored in metres, bevelled, baked.
   blender -b -P architecture.py -- name [name ...]      (jobs run in parallel)"""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bl import *
start()
def R(seed): return np.random.default_rng(abs(int(seed)))
B = grid_box
def S(): return Shape()

# ------------------------------------------------------------------ classical
def column_shape(h=6.0, r=.52, mat='marble', broken=0, seed=1, plinth=True):
    s = S(); base = 0.
    if plinth: s.merge(B((r * 2.7, .22, r * 2.7), mat, .4, .025, seed=seed), (0, .11, 0)); s.merge(lathe([(r * 1.25, .22), (r * 1.33, .28), (r * 1.33, .36), (r * 1.2, .42), (r * 1.08, .46)], mat, 40)); base = .46
    top = h - .62 if not broken else h; n = 16; ys = np.linspace(base, top, n); t = np.linspace(0, 1, n) * (1 if not broken else .7); rad = r * (1 - .17 * t + .035 * np.sin(np.pi * t))
    shaft = lathe(list(zip(rad, ys)), mat, 80, flute=20, depth=.085)
    v = np.array(shaft.v)
    for k in range(1, 4):                                          # drum joints
        y = base + (top - base) * k / 4; q = np.exp(-((v[:, 1] - y) / .03)**2) * .025; v[:, [0, 2]] *= (1 - q)[:, None]
    chip = np.clip(gnoise(v, .35, seed, 3) - .34, 0, 1) * .20; d = unit(v * [1, 0, 1]); v -= d * chip[:, None]
    if broken:
        # One fracture height field drives both the shaft rim and its rough cap.
        tilt = R(seed).normal(size=2) * .42; crack = lambda q: np.clip(top - .30 - np.abs(gnoise(q * [1, 0, 1], .62, seed + 4, 2)) * .42 + q[:, 0] * tilt[0] + q[:, 2] * tilt[1] + gnoise(q * [1, 0, 1], .13, seed + 9, 2) * .035, base + .35, top)
        keep = [i for i, f in enumerate(shaft.f) if len(f) <= 4]; shaft.f, shaft.m, shaft.uv = [[k[i] for i in keep] for k in (shaft.f, shaft.m, shaft.uv)]
        lim = crack(v); v[:, 1] = base + (v[:, 1] - base) * (lim - base) / (top - base); a = np.linspace(0, 2 * np.pi, 81)[:80]; rim = v[-80:] if abs(v[-1, 1] - lim[-1]) < 1e-6 else v[80 * (n - 1):80 * n]; P = []
        for q in np.linspace(1, .0, 9): ring = rim * [q, 1, q]; ring[:, 1] = crack(ring) if q < 1 else rim[:, 1]; P.append(ring)
        k = 80; s.add(np.concatenate(P), [[j * k + i, j * k + (i + 1) % k, (j + 1) * k + (i + 1) % k, (j + 1) * k + i][::-1] for j in range(8) for i in range(k)], mat)
    shaft.v = [tuple(q) for q in v]; s.merge(shaft)
    if not broken:
        e = rad[-1]; s.merge(lathe([(e * .97, top - .10), (e * 1.03, top - .07), (e * 1.03, top - .02), (e * 1.02, top), (e * 1.18, top + .10), (e * 1.42, top + .22), (e * 1.52, top + .30), (e * 1.48, top + .34)], mat, 48)); s.merge(B((e * 3.25, .28, e * 3.25), mat, .4, .02, seed=seed + 2), (0, top + .48, 0))
    return s

def rubble(s, count, area, seed, mat='marble', big=.5):
    r = R(seed)
    for i in range(count):
        q = r.uniform(.12, big, 3) * [1.3, .8, 1]; s.merge(B(tuple(q), mat, .3, .04, jitter=.09, seed=i + seed), (r.uniform(-area, area), q[1] * .3, r.uniform(-area, area)), r.uniform(0, 6), 1, r.uniform(-.4, .4), r.uniform(-.4, .4))

def temple():
    s = S(); W, D, H = 17.0, 13.0, 6.6; steps = 3
    for k in range(steps):
        g = (steps - k) * .42; y = k * .34
        for side in (-1, 1):
            nz = 9
            for i in range(nz): s.merge(B((.9, .34, (D + g * 2) / nz - .012), 'marble', .6, .03, .012, i + k * 20), (side * (W / 2 + g - .45), y + .17, -(D + g * 2) / 2 + (i + .5) * (D + g * 2) / nz))
        nx = 11
        for z in (-1, 1):
            for i in range(nx): s.merge(B(((W + g * 2) / nx - .012, .34, .9), 'marble', .6, .03, .012, i + k * 31 + 7), (-(W + g * 2) / 2 + (i + .5) * (W + g * 2) / nx, y + .17, z * (D / 2 + g - .45)))
    r = R(4); y0 = steps * .34; nx, nz = 9, 7
    for i in range(nx):
        for j in range(nz): s.merge(B((W / nx - .015, .3, D / nz - .015), 'limestone', .7, .018, .01, i * 9 + j), (-W / 2 + (i + .5) * W / nx, y0 - .15 + r.uniform(-.012, .006), -D / 2 + (j + .5) * D / nz))
    xs = np.linspace(-W / 2 + .95, W / 2 - .95, 6); zs = np.linspace(D / 2 - .95, -D / 2 + .95, 5); ruined = {(-1, 3): 3.4, (1, 2): 4.6, (1, 3): 2.1, (1, 4): 1.2}
    full, seen = column_shape(H, .60), []
    for i, x in enumerate(xs): s.merge(full, (x, y0, zs[0]), i * .7)
    for side in (-1, 1):
        for j, z in enumerate(zs[1:], 1):
            h = ruined.get((side, j)); s.merge(column_shape(h, .60, broken=1, seed=j * 3 + side) if h else full, (side * xs[-1], y0, z), j)
    yt = y0 + H
    def entab(length, at, yaw, seed):                              # architrave, triglyph frieze, cornice
        n = max(int(length / 2.7), 1)
        for i in range(n): s.merge(B((length / n - .02, .62, 1.05), 'marble', .5, .03, .012, seed + i), np.array(at) + np.array([math.cos(yaw), 0, -math.sin(yaw)]) * (-length / 2 + (i + .5) * length / n) + [0, .31, 0], yaw)
        ax = np.array([math.cos(yaw), 0, -math.sin(yaw)]); out = np.array([math.sin(yaw), 0, math.cos(yaw)])
        s.merge(B((length, .60, .92), 'limestone', .5, .01, 0, seed), np.array(at) + [0, .92, 0], yaw); m = int(length / .92)
        for i in range(m):
            c = np.array(at) + ax * (-length / 2 + (i + .5) * length / m) + out * .48 + [0, .92, 0]
            for q in (-.15, 0, .15): s.merge(B((.10, .56, .09), 'marble', .5, .022, 0, i), c + ax * q, yaw)
            s.merge(B((.46, .06, .12), 'marble', .5, .012, 0, i), c + [0, -.33, 0], yaw)
        s.merge(B((length + .7, .16, 1.55), 'marble', .55, .03, .012, seed + 5), np.array(at) + [0, 1.30, 0], yaw); s.merge(B((length + .9, .15, 1.75), 'marble', .55, .045, .012, seed + 6), np.array(at) + [0, 1.45, 0], yaw)
    entab(W - .8, (0, yt, zs[0]), 0, 11); entab(zs[0] - zs[2] + 1.0, (-xs[-1], yt, (zs[0] + zs[2]) / 2), -math.pi / 2, 40); entab(zs[0] - zs[1] + .9, (xs[-1], yt, (zs[0] + zs[1]) / 2), math.pi / 2, 60)
    # pediment: raking cornice, recessed tympanum with bronze tide-disc
    y = yt + 1.53; h = 2.35; w = W / 2 + .1; zf = zs[0]
    tri = [(-w + .5, y, zf + .12), (w - .5, y, zf + .12), (0, y + h - .1, zf + .12)]; back = [(p[0], p[1], zf - .45) for p in tri]; s.add(tri + back, [[0, 1, 2], [5, 4, 3], [0, 3, 4, 1], [1, 4, 5, 2], [2, 5, 3, 0]], 'limestone')
    L = math.hypot(w, h); a = math.atan2(h, w)
    for sd in (-1, 1):
        for i in range(6):
            t = (i + .5) / 6; c = np.array([sd * w * (1 - t), y + h * t, zf]); s.merge(B((L / 6 - .015, .22, 1.5), 'marble', .5, .035, .012, i + 70), c + [0, .06, .05], 0, 1, 0, -sd * a); s.merge(B((L / 6 - .015, .12, 1.72), 'marble', .5, .03, .012, i + 80), c + [0, .22, .07], 0, 1, 0, -sd * a)
    s.merge(lathe([(.02, .10), (.30, .10), (.36, .05), (.62, .05), (.68, .12), (.80, .12), (.84, 0)], 'bronze', 48), (0, y + .86, zf + .13), 0, 1, math.pi / 2)
    for sd in (-1, 1):
        for i in range(5): x = sd * (1.35 + i * .95); s.merge(sweep([(x + .42 * math.cos(q) * (1 - q / 9), y + .32 + (.30 - i * .035) * math.sin(q) + .1, zf + .16) for q in np.linspace(0, 5.2, 14)], .045 - i * .004, 'marble', 6))
    for x in (-w, 0, w): s.merge(lathe([(.10, 0), (.24, .05), (.12, .16), (.08, .3), (.26, .55), (.30, .75), (.12, .9), (.02, 1.0)], 'marble', 16), (x * .97, y + (h if x == 0 else 0) + .25, zf + .05), 0, 1.1)
    # cella wall behind the painted panel
    for row in range(9):
        n = 8 + row % 2; ww = 12.4
        for i in range(n): s.merge(B((ww / n - .015, .60 - .012, .9), 'limestone', .6, .028, .014, row * 12 + i), (-ww / 2 + (i + .5) * ww / n, y0 + .30 + row * .60, -2.6))
    for sd in (-1, 1):
        for row in range(6):
            for i in range(4): s.merge(B((.8, .588, 1.0), 'limestone', .6, .028, .014, row * 7 + i), (sd * 5.8, y0 + .30 + row * .60, -3.4 - i * 1.01))
    rubble(s, 26, 5.5, 9)
    return s, dict(ao_dist=2.6, rays=22)

def column_a(): return column_shape(5.4, .50), {}
def column_b(): s = column_shape(3.4, .50, broken=1, seed=5); rubble(s, 5, 1.1, 3, big=.4); return s, {}
def column_c(): s = column_shape(2.0, .50, broken=1, seed=9); rubble(s, 7, 1.2, 8, big=.45); return s, {}
def fallen():
    s = S(); d = column_shape(1.5, .50, broken=1, seed=13, plinth=False)
    for i, (x, z, y) in enumerate(((-1.7, 0, .1), (.1, .25, .5), (1.9, -.15, 1.0))): s.merge(d, (x, .42, z), y, 1, 0, math.pi / 2 + .05 * i)
    s.merge(B((1.5, .28, 1.5), 'marble', .4, .03, .03, 4), (3.3, .5, .6), .4, 1, .3, .9); rubble(s, 9, 2.2, 5); return s, {}
def bellhouse():
    s = S(); 
    for x in (-1.6, 1.6): s.merge(column_shape(5.2, .50, seed=int(x * 9)), (x, 0, 0))
    s.merge(B((5.0, .5, 1.25), 'marble', .45, .035, .015, 3), (0, 5.45, 0)); s.merge(B((5.5, .2, 1.6), 'marble', .45, .04, .015, 4), (0, 5.8, 0)); s.merge(B((2.9, .42, 1.1), 'marble', .4, .05, .04, 5), (-.7, 6.1, 0), 0, 1, 0, .03)
    s.merge(lathe([(.03, 2.55), (.10, 2.52), (.16, 2.42), (.42, 2.30), (.52, 2.05), (.56, 1.6), (.63, 1.15), (.78, .82), (.90, .70), (.92, .62), (.84, .62), (.72, .80), (.55, 1.2), (.48, 1.7), (.40, 2.15), (.05, 2.3)], 'bronze', 48, caps=False), (0, 2.2, 0))
    for y in (.95, 1.75, 2.12): s.merge(lathe([(.70 - .14 * y / 2.1 + .02, y - .03), (.73 - .14 * y / 2.1 + .03, y), (.70 - .14 * y / 2.1 + .02, y + .03)], 'bronze', 48, caps=False), (0, 2.2, 0), 0, .98)
    s.merge(sweep([(0, 4.7, 0), (0, 5.25, 0)], .07, 'iron', 8))
    for k in range(2): s.merge(lathe([(3.0 - k * .5, k * .13), (3.0 - k * .5, .12 + k * .13), (2.9 - k * .5, .14 + k * .13), (0.01, .14 + k * .13)], 'limestone', 40), (0, -.10, 1.0))
    return s, {}
def clapper():
    # The bell's tongue, hung from its pivot: only memories still have one.
    s = S(); s.merge(sweep([(0, 0, 0), (.02, -.75, 0), (0, -1.38, 0)], [.040, .036, .050], 'iron', 10))
    s.merge(lathe([(.01, -1.72), (.07, -1.70), (.135, -1.60), (.150, -1.50), (.120, -1.40), (.05, -1.32), (.01, -1.31)], 'iron', 20)); return s, {}
def moonwell():
    s = S(); ang = np.linspace(0, 2 * np.pi, 13)[:-1]
    for k, (r, y, h) in enumerate(((2.35, 0, .17), (1.95, .16, .17))):
        for i in range(14): a = i / 14 * 2 * np.pi + k * .2; s.merge(B((2 * np.pi * r / 14 - .02, h, .62), 'marble', .35, .03, .015, i + k * 20), (math.sin(a) * (r - .3), y + h / 2, math.cos(a) * (r - .3)), a)
    s.merge(lathe([(1.68, .25), (1.70, .36), (1.52, .42), (1.46, .55), (1.48, .78), (1.60, .86), (1.66, .92), (1.66, 1.0), (1.60, 1.04), (1.36, 1.04), (1.30, 1.0), (1.26, .82), (1.1, .72), (.01, .70)], 'marble', 64)); s.merge(lathe([(1.475, .60), (1.50, .62), (1.50, .70), (1.475, .72)], 'bronze', 64, caps=False))
    for a in ang: s.merge(lathe([(.02, .035), (.07, .03), (.09, 0)], 'bronze', 16), (math.sin(a) * 1.50, .66, math.cos(a) * 1.50), a, 1, math.pi / 2)
    # four crescent-bearing bronze stems
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4; c = np.array([math.sin(a) * 1.5, 1.0, math.cos(a) * 1.5]); s.merge(lathe([(.10, 0), (.11, .05), (.05, .10), (.035, .5), (.045, .54), (.03, .60)], 'bronze', 12), c)
        s.merge(sweep([c + [math.cos(a) * .17 * math.sin(q), .74 + -.17 * math.cos(q), -math.sin(a) * .17 * math.sin(q)] for q in np.linspace(-2.3, 2.3, 18)], [.006 + .026 * math.sin(np.pi * k / 17) for k in range(18)], 'bronze', 8))
    return s, {}
def fountain():
    s = S(); s.merge(lathe([(1.35, 0), (1.35, .14), (1.30, .16), (.01, .16)], 'limestone', 48)); s.merge(lathe([(1.02, .15), (1.06, .22), (.94, .28), (.92, .44), (1.02, .54), (1.05, .62), (1.0, .66), (.86, .66), (.82, .62), (.80, .48), (.01, .44)], 'marble', 56))
    s.merge(lathe([(.22, .44), (.24, .5), (.14, .58), (.11, .85), (.13, 1.0), (.20, 1.06), (.46, 1.14), (.54, 1.22), (.52, 1.25), (.44, 1.22), (.06, 1.15), (.05, 1.3), (.09, 1.38), (.04, 1.5), (.01, 1.52)], 'marble', 40), (0, 0, -.1)); s.merge(lathe([(.15, .92), (.165, .95), (.15, .98)], 'bronze', 32, caps=False), (0, 0, -.1)); return s, {}
def arch():
    s = S(); half, rise, spring = 2.55, 2.55, 2.75; r = R(2)
    for sd in (-1, 1):
        for row in range(6):
            n = 2 if row % 2 else 1
            for i in range(n): s.merge(B((1.25 / n - .012, .45 - .012, 1.25), 'masonry' if 0 else 'limestone', .4, .035, .02, row * 3 + i + 5 * sd), (sd * (half + .62) + ((i + .5) / n - .5) * 1.25, .225 + row * .45, 0))
        s.merge(B((1.5, .16, 1.48), 'marble', .4, .035, .01, 9), (sd * (half + .62), spring + .03, 0)); s.merge(B((1.5, .26, 1.5), 'marble', .4, .04, .015, 8), (sd * (half + .62), .13, 0))
    n = 17
    for i in range(n):
        a = math.pi * (i + .5) / n; c = np.array([math.cos(a) * (half + .36), spring + .12 + math.sin(a) * (rise + .36), 0]); key = i == n // 2
        s.merge(B((.74 + key * .16, math.pi * (half + .36) / n - .014 + key * .04, 1.15 + key * .16), 'marble' if key else 'limestone', .4, .03, .016, i), c, 0, 1, 0, a)
    for i in range(23):
        a = math.pi * (i + .5) / 23; c = np.array([math.cos(a) * (half + .90), spring + .12 + math.sin(a) * (rise + .90), 0])
        if r.random() < .82: s.merge(B((.30, .46, 1.0), 'masonry', .4, .05, .03, i + 40), c, 0, 1, 0, a)
    s.merge(lathe([(.02, .07), (.16, .06), (.20, .02), (.25, .05), (.29, 0)], 'bronze', 32), (0, spring + rise + .5, .68), 0, 1, math.pi / 2)
    for sd in (-1, 1): s.merge(B((3.4, 1.15, .7), 'masonry', .4, .06, .04, 12), (sd * 5.5, .57, 0)); s.merge(B((3.5, .14, .84), 'limestone', .5, .04, .03, 13), (sd * 5.5, 1.2, 0))
    return s, {}
def stele():
    s = S(); s.merge(B((2.0, .28, 1.1), 'limestone', .4, .04, .02, 1), (0, .14, 0)); s.merge(B((1.66, .22, .84), 'limestone', .4, .035, .02, 2), (0, .38, 0)); s.merge(B((1.30, 1.75, .34), 'marble', .28, .03, .012, 3), (0, 1.36, 0))
    s.merge(lathe([(.001, -.17), (.65, -.17), (.65, .17), (.001, .17)], 'marble', 40), (0, 2.23, 0), 0, 1, math.pi / 2); s.merge(lathe([(.50, 0), (.50, .05), (.44, .05), (.42, 0)], 'marble', 40, caps=False), (0, 2.22, .17), 0, 1, math.pi / 2)
    s.merge(lathe([(.02, .05), (.18, .05), (.21, .02), (.25, 0)], 'bronze', 32), (0, 2.22, .17), 0, 1, math.pi / 2)
    for i in range(6): s.merge(B((.86 - (i % 3) * .14, .028, .02), 'limestone', .5, .008, 0, i), (-(i % 2) * .05, 1.72 - i * .15, .172))
    s.merge(B((.75, .30, .05), 'limestone', .2, .02, .09, 21), (.05, .85, .165)); return s, {}
def tablet():
    s = S(); s.merge(B((1.5, .30, 1.1), 'limestone', .4, .05, .03, 1), (0, .15, 0)); s.merge(B((1.2, .22, .8), 'limestone', .4, .04, .02, 2), (0, .40, 0)); t = S(); t.merge(B((1.0, 1.7, .22), 'marble', .25, .035, .018, 3)); t.merge(B((1.16, .13, .34), 'marble', .3, .03, .01, 4), (0, .90, 0))
    for x in (-.43, .43): t.merge(B((.05, 1.6, .05), 'bronze', .4, .012), (x, 0, .11))
    for y in (-.76, .76): t.merge(B((.82, .05, .05), 'bronze', .4, .012), (0, y, .11))
    s.merge(t, (0, 1.34, 0), 0, 1, -.16); return s, {}
def brazier():
    s = S(); s.merge(lathe([(.42, 0), (.44, .10), (.30, .16), (.26, .24)], 'marble', 32))
    for i in range(3): a = i * 2.094; s.merge(sweep([(math.sin(a) * .30, .2, math.cos(a) * .30), (math.sin(a) * .16, .55, math.cos(a) * .16), (math.sin(a) * .15, .85, math.cos(a) * .15), (math.sin(a) * .34, 1.22, math.cos(a) * .34), (math.sin(a) * .42, 1.36, math.cos(a) * .42)], .032, 'bronze', 8))
    s.merge(lathe([(.02, .98), (.18, 1.0), (.36, 1.12), (.46, 1.28), (.50, 1.38), (.54, 1.40), (.54, 1.44), (.48, 1.44), (.40, 1.30), (.2, 1.18), (.01, 1.16)], 'bronze', 40)); s.merge(lathe([(.17, .60), (.19, .63), (.17, .66)], 'bronze', 24, caps=False)); r = R(1)
    for i in range(14): s.merge(B(tuple(r.uniform(.08, .16, 3)), 'iron', .3, .02, .02, i), (r.uniform(-.28, .28), 1.30 + r.uniform(0, .07), r.uniform(-.28, .28)), r.uniform(0, 6), 1, r.uniform(0, 3)); 
    return s, {}

# --------------------------------------------------------------------- village
def plank_door(s, at, w, h, yaw=0, mat='paint_blue'):
    d = S(); n = 5
    for i in range(n): d.merge(B((w / n - .008, h, .06), mat, .5, .008, 0, i, uv_axis=1), (-w / 2 + (i + .5) * w / n, h / 2, 0))
    for y in (.35, h - .35): d.merge(B((w, .12, .05), mat, .5, .01, 0, 7), (0, y, .05))
    d.merge(lathe([(.02, .05), (.05, .04), (.05, 0)], 'bronze', 12), (w * .32, h * .5, .06), 0, 1, math.pi / 2)
    d.merge(B((w + .34, .22, .30), 'limestone', .4, .03, .012, 3), (0, h + .10, .02)); d.merge(B((w + .4, .14, .55), 'limestone', .4, .03, .015, 4), (0, .02, .16))
    for x in (-1, 1): d.merge(B((.16, h, .26), 'limestone', .4, .025, .01, 5 + x), (x * (w / 2 + .08), h / 2, .02))
    s.merge(d, at, yaw)
def window(s, at, w, h, yaw=0, open_=1.9, seed=0, box=True):
    d = S(); d.merge(B((w, h, .06), 'iron', .5, .005), (0, h / 2, -.05))
    for x in (-1, 1): d.merge(B((.10, h + .1, .16), 'limestone', .4, .02), (x * (w / 2 + .05), h / 2, .02))
    d.merge(B((w + .34, .12, .24), 'limestone', .4, .025, .008), (0, h + .06, .03)); d.merge(B((w + .4, .10, .30), 'limestone', .4, .025, .008), (0, -.05, .06)); d.merge(B((.05, h, .05), 'paint_blue', .5, .008), (0, h / 2, 0)); d.merge(B((w, .05, .05), 'paint_blue', .5, .008), (0, h * .55, 0))
    for x in (-1, 1):
        sh = S(); sw = w / 2
        for q in (-1, 1): sh.merge(B((.05, h, .045), 'paint_blue', .5, .008, uv_axis=1), (q * (sw / 2 - .025), h / 2, 0))
        for i in range(int(h / .085)): sh.merge(B((sw - .07, .075, .016), 'paint_blue', .6, 0, 0, i), (0, .05 + i * .085, 0), 0, 1, .5)
        a = x * open_; c = np.array([x * (w / 2 + .03), 0, .06]); s_ = S().merge(sh, (-x * sw / 2, 0, 0)); d.merge(s_, c, a if x > 0 else a)
    if box:
        d.merge(B((w + .1, .20, .22), 'terracotta', .3, .025, .008), (0, -.16, .27))
    s.merge(d, at, yaw)
def roof_tiles(s, w, d, y, pitch, over=.35, seed=0):
    r = R(seed); run = d / 2 + over; L = run / math.cos(pitch); rows, cols = int(L / .36), int((w + over * 2) / .27); q = np.linspace(0, np.pi, 6)
    for sd in (-1, 1):
        for i in range(cols + 1):
            x = -(w / 2 + over) + i * (w + over * 2) / cols
            for j in range(rows):
                t0, t1 = j / rows, min((j + 1.22) / rows, 1.02); dy = r.uniform(-.008, .012); pts = []
                for t, k, lift in ((t0, 1.06, .030), (t1, .86, .006)):
                    # t runs eave to ridge; lower lips overlap the course below
                    for a in q: pts.append((x + math.cos(a) * .115 * k + r.uniform(-.003, .003), y + run * t * math.tan(pitch) + math.sin(a) * .085 * k + lift + dy, sd * (run * (1 - t))))
                m = len(q); f = [[a, a + 1, m + a + 1, m + a] for a in range(m - 1)]; s.add(pts + [(p[0], p[1] - .016, p[2]) for p in pts], f + [[c + 2 * m for c in g[::-1]] for g in f] + [[a, a + 2 * m, a + 1 + 2 * m, a + 1] for a in range(m - 1)], 'terracotta')
        c = np.array([0, y + run * math.tan(pitch) / 2 - .03, sd * run / 2]); s.merge(B((w + over * 2, .07, L), 'terracotta', .7, .01), c, 0, 1, sd * pitch)
        for i in range(int(w / .62)): s.merge(B((.09, .11, .5), 'timber_dark', .5, .01, 0, i), (-w / 2 + .3 + i * .62, y - .06 + .04, sd * (d / 2 + .16)), 0, 1, sd * pitch)
    for i in range(int((w + over * 2) / .38)):
        x = -(w / 2 + over) + .19 + i * .38; s.merge(lathe([(.15, -.21), (.13, .21)], 'terracotta', 12, arc=.5, caps=False), (x, y + run * math.tan(pitch) + .02, 0), 0, 1, 0, -math.pi / 2) if 0 else s.merge(sweep([(x - .2, y + run * math.tan(pitch) + .02, 0), (x + .2, y + run * math.tan(pitch) + .035, 0)], [.13, .155], 'terracotta', 10))
def walls(s, w, h, d, at=(0, 0, 0), seed=0, mat='plaster'):
    b = B((w, h, d), mat, .42, .11, 0, seed, segs=4); v = np.array(b.v); o = unit(v * [1 / w, 0, 1 / d]); v += o * (gnoise(v + seed * 5, 1.3, seed, 3) * .045)[:, None]; v[:, [0, 2]] *= (1 - .018 * (v[:, 1:2] + h / 2)); b.v = [tuple(q) for q in v]; s.merge(b, np.array(at) + [0, h / 2, 0])
    r = R(seed + 3)
    for i in range(int((w + d) * 2.2)):                             # exposed footing stones
        e = r.integers(4); u = r.uniform(-.5, .5); p = [(u * w, d / 2), (u * w, -d / 2), (w / 2, u * d), (-w / 2, u * d)][e]; q = r.uniform(.2, .42, 3) * [1, .62, .5]; s.merge(B(tuple(q), 'limestone', .3, .05, .05, i), np.array(at) + [p[0], q[1] * .35, p[1]], [0, 0, math.pi / 2, math.pi / 2][e])
def chimney(s, at):
    s.merge(B((.6, 1.1, .6), 'plaster', .4, .06, .015, 5), np.array(at) + [0, .5, 0]); s.merge(B((.78, .1, .78), 'limestone', .4, .025), np.array(at) + [0, 1.08, 0])
    for x in (-.24, .24):
        for z in (-.24, .24): s.merge(B((.12, .22, .12), 'terracotta', .4, .015), np.array(at) + [x, 1.24, z])
    s.merge(B((.8, .07, .8), 'terracotta', .4, .02), np.array(at) + [0, 1.38, 0])
def house_a():
    s = S(); w, h, d = 5.6, 3.3, 5.0; walls(s, w, h, d, seed=2); roof_tiles(s, w, d, h, .42, seed=3)
    for sd in (-1, 1): z = sd * w / 2; g = [(z * .985, h - .05, -d / 2 + .05), (z * .985, h - .05, d / 2 - .05), (z * .985, h + (d / 2) * math.tan(.42) + .06, 0)]; g2 = [(p[0] - sd * .25, p[1], p[2]) for p in g]; s.add(g + g2, [[0, 1, 2], [5, 4, 3], [0, 3, 4, 1], [1, 4, 5, 2], [2, 5, 3, 0]], 'plaster')
    plank_door(s, (-1.2, .05, d / 2), 1.0, 2.05); window(s, (1.25, 1.05, d / 2 + .02), .95, 1.15, seed=1); window(s, (w / 2 + .01, 1.05, .3), .95, 1.15, math.pi / 2, seed=2); window(s, (-w / 2 - .01, 1.1, -.4), .9, 1.1, -math.pi / 2, 2.3, 3); chimney(s, (1.6, h + .75, -.9)); return s, dict(ao_dist=1.6, rays=22)
def house_b():
    s = S(); walls(s, 5.4, 3.0, 5.4, seed=5); walls(s, 3.3, 2.7, 5.2, (-1.0, 3.0, 0), 6)
    s.merge(B((5.6, .16, 5.6), 'limestone', .5, .05, .015, 4), (0, 3.03, 0)); t = S(); roof_tiles(t, 3.3, 5.2, 0, .40, .3, 7); s.merge(t, (-1.0, 5.7, 0))
    for sd in (-1, 1): x = -1.0 + sd * 1.62; g = [(x, 5.66, -2.5), (x, 5.66, 2.5), (x, 5.7 + 2.6 * math.tan(.40) + .04, 0)]; g2 = [(p[0] - sd * .25, p[1], p[2]) for p in g]; s.add(g + g2, [[0, 1, 2], [5, 4, 3], [0, 3, 4, 1], [1, 4, 5, 2], [2, 5, 3, 0]], 'plaster')
    for z in (-2.72, 2.72): s.merge(B((2.0, .62, .18), 'plaster', .4, .06, .01, 3), (1.72, 3.4, z))
    s.merge(B((.18, .62, 5.5), 'plaster', .4, .06, .01, 4), (2.65, 3.4, 0)); plank_door(s, (.9, .05, 2.72), 1.05, 2.1); window(s, (-1.4, 1.0, 2.74), .95, 1.2, seed=4); window(s, (-1.0, 3.95, 2.62), .85, 1.05, seed=5); window(s, (2.72, 1.0, .9), .95, 1.2, math.pi / 2, seed=6); window(s, (-2.72, 1.0, 0), .95, 1.2, -math.pi / 2, seed=7); plank_door(s, (.67, 3.1, .6), .9, 1.9, math.pi / 2)
    for i in range(10): s.merge(B((1.15, .30, .34), 'limestone', .4, .03, .012, i), (3.30, .15 + i * .30, 2.4 - i * .33)); s.merge(B((1.0, max(i * .30, .05), .34), 'plaster', .5, .02, .01, i), (3.28, i * .15, 2.4 - i * .33))
    for x in (.9, 2.4):
        for z in (-2.2, 2.2): s.merge(sweep([(x, 3.1, z), (x, 5.3, z)], .05, 'timber_dark', 8))
    for z in (-2.2, 2.2): s.merge(sweep([(.7, 5.3, z), (2.7, 5.3, z)], .05, 'timber_dark', 8))
    for i in range(6): x = .8 + i * .34; s.merge(sweep([(x, 5.38, -2.5), (x, 5.38, 2.5)], .032, 'timber', 6))
    return s, dict(ao_dist=1.6, rays=20)
def chapel():
    s = S(); walls(s, 4.4, 3.1, 4.6, seed=8); s.merge(lathe([(1.75, 3.0), (1.78, 3.2), (1.70, 3.24), (1.68, 3.9), (1.80, 3.96), (1.80, 4.05), (1.70, 4.08)], 'plaster', 40)); q = np.linspace(0, np.pi / 2 - .05, 12); s.merge(lathe([(1.70 * math.cos(a), 4.06 + 1.55 * math.sin(a)) for a in q] + [(.01, 5.62)], 'dome', 48)); s.merge(lathe([(.10, 5.58), (.12, 5.7), (.05, 5.76), (.09, 5.86), (.02, 5.98)], 'bronze', 16))
    s.merge(lathe([(.16, 0), (.16, .04), (.12, .04), (.11, 0)], 'bronze', 20, caps=False), (0, 6.12, -.02), 0, 1, math.pi / 2)
    for i in range(8): a = i * math.pi / 4; s.merge(B((.34, .5, .1), 'iron', .4, .04), (math.sin(a) * 1.66, 3.55, math.cos(a) * 1.66), a)
    plank_door(s, (0, .05, 2.32), 1.1, 2.1); s.merge(sweep([(.72 * math.cos(a), 2.25 + .62 * math.sin(a), 2.38) for a in np.linspace(0, np.pi, 14)], .09, 'limestone', 8)); window(s, (2.24, 1.2, 0), .75, 1.0, math.pi / 2, seed=2, box=False); window(s, (-2.24, 1.2, 0), .75, 1.0, -math.pi / 2, seed=2, box=False)
    for x in (-.62, .62): s.merge(B((.34, 1.5, .5), 'plaster', .4, .07, .01, 3), (x, 3.8, 2.05))
    s.merge(B((1.7, .3, .55), 'plaster', .4, .08, .01, 4), (0, 4.62, 2.05)); s.merge(lathe([(.03, .42), (.12, .38), (.16, .15), (.24, 0), (.20, 0)], 'bronze', 20, caps=False), (0, 3.85, 2.05)); return s, dict(ao_dist=1.6, rays=22)
def lighthouse():
    s = S(); s.merge(lathe([(3.1, 0), (3.1, .5), (2.95, .55), (2.9, 1.2), (2.75, 1.25)], 'masonry', 56)); ys = np.linspace(1.2, 11.6, 18); b = lathe([(2.45 - .78 * ((y - 1.2) / 10.4)**.85, y) for y in ys], 'plaster', 64); v = np.array(b.v); v += unit(v * [1, 0, 1]) * (gnoise(v, 1.5, 4, 3) * .03)[:, None]; b.v = [tuple(q) for q in v]; s.merge(b)
    for y, r in ((4.4, 2.26), (8.0, 1.98)): s.merge(lathe([(r, y - .12), (r + .09, y - .08), (r + .09, y + .08), (r, y + .12)], 'limestone', 56, caps=False))
    s.merge(lathe([(1.7, 11.3), (1.95, 11.5), (2.35, 11.75), (2.42, 11.8), (2.42, 11.95), (1.0, 11.97)], 'limestone', 56))
    for i in range(20): a = i / 20 * 2 * np.pi; s.merge(sweep([(math.sin(a) * 2.28, 11.95, math.cos(a) * 2.28), (math.sin(a) * 2.28, 12.85, math.cos(a) * 2.28)], .025, 'iron', 6)); s.merge(B((.16, .3, .4), 'limestone', .4, .02), (math.sin(a) * 2.05, 11.55, math.cos(a) * 2.05), a)
    for y in (12.4, 12.87): s.merge(sweep([(math.sin(a) * 2.28, y, math.cos(a) * 2.28) for a in np.linspace(0, 2 * np.pi, 41)[:-1]], .03, 'iron', 6, True))
    s.merge(lathe([(1.35, 11.95), (1.38, 12.5), (1.30, 12.55)], 'limestone', 40))
    for i in range(10): a = i / 10 * 2 * np.pi; s.merge(sweep([(math.sin(a) * 1.28, 12.5, math.cos(a) * 1.28), (math.sin(a) * 1.28, 14.2, math.cos(a) * 1.28)], .045, 'bronze', 6))
    s.merge(lathe([(1.55, 14.15), (1.62, 14.2), (1.60, 14.3), (1.30, 14.62), (.8, 14.98), (.2, 15.2), (.12, 15.35), (.18, 15.5), (.02, 15.75)], 'bronze', 40)); s.merge(lathe([(.3, 12.5), (.34, 12.7), (.16, 12.8), (.14, 13.0), (.4, 13.05)], 'bronze', 24)); s.merge(lathe([(.02, 13.05), (.38, 13.2), (.46, 13.45), (.38, 13.7), (.02, 13.85)], 'lamp', 24)); plank_door(s, (0, .55, 2.36), 1.05, 2.0)
    for y, a in ((5.6, .3), (8.9, -.5)): r = 2.43 - .78 * ((y - 1.2) / 10.4)**.85; window(s, (math.sin(a) * r, y, math.cos(a) * r), .6, .95, a, box=False)
    return s, dict(ao_dist=2.0, rays=20)
def drywall():
    s = S(); r = R(12)
    for row in range(4):
        x = -2.1
        while x < 2.05: w = r.uniform(.28, .62); hh = .24; s.merge(B((w, hh, r.uniform(.42, .60) - row * .035), 'limestone', .3, .055, .045, int(x * 90) + row), (x + w / 2, .12 + row * .225, r.uniform(-.03, .03)), r.uniform(-.06, .06), 1, 0, r.uniform(-.05, .05)); x += w + .012
    x = -2.1
    while x < 2.05: w = r.uniform(.4, .75); s.merge(B((w, .12, .62), 'limestone', .3, .04, .03, int(x * 50)), (x + w / 2, .98, 0), r.uniform(-.05, .05), 1, 0, r.uniform(-.05, .05)); x += w + .02
    return s, {}
def stairs():
    s = S(); r = R(6)                                                 # one 3.8 m wide tread, instanced up the slope
    x = -1.95
    while x < 1.9: w = min(r.uniform(.7, 1.3), 1.95 - x); s.merge(B((w - .015, .24, .62), 'marble', .32, .035, .02, int(x * 40)), (x + w / 2, r.uniform(-.008, .008), 0), r.uniform(-.012, .012)); x += w
    return s, dict(ao_dist=.5, ground=False, splash=False)
def flagstone():
    s = S(); s.merge(B((1, .16, 1), 'limestone', .25, .06, .05, 3, segs=3)); return s, dict(ao_dist=.4, ground=False, splash=False)
def pier():
    s = S(); r = R(4); L = 13.0; n = 32
    for i in range(n): s.merge(B((4.5 + r.uniform(-.10, .10), .10, L / n - .022), 'timber', .7, .014, .004, i), (r.uniform(-.04, .04), -.05 + r.uniform(-.006, .004), (i + .5) * L / n), r.uniform(-.006, .006))
    for x in (-1.9, 0, 1.9): s.merge(B((.22, .26, L), 'timber_dark', .8, .02), (x, -.24, L / 2))
    for k in range(6):
        z = .5 + k * 2.4; s.merge(B((4.7, .24, .24), 'timber_dark', .8, .02), (0, -.46, z))
        for x in (-2.15, 2.15): y = 1.05 if k % 2 == 1 else .06; s.merge(sweep([(x, -5.2, z), (x + .03, -2, z), (x, y, z)], [.19, .17, .155], 'timber_dark', 12)); 
        if k % 2 == 1:
            for x in (-2.15, 2.15): s.merge(lathe([(.17, 0), (.18, .03), (.10, .09), (.01, .10)], 'timber', 12), (x, 1.05, z))
    for x in (-2.15, 2.15):
        for a, b in ((2.9, 7.7), (7.7, 12.5)): s.merge(sweep([(x, .92 - .32 * math.sin(np.pi * t), a + (b - a) * t) for t in np.linspace(0, 1, 13)], .032, 'rope', 7))
    for x, z in ((-1.75, 4.3), (1.8, 9.1)): s.merge(lathe([(.13, 0), (.10, .08), (.09, .2), (.16, .27), (.15, .33), (.01, .35)], 'iron', 16), (x, 0, z))
    return s, dict(ao_dist=1.2, ground=False, splash=False, rays=22)
def hull(s, L, W, H, mat='timber_dark', strakes=9, sheer=.55, n=22):
    t = np.linspace(-1, 1, n); half = W / 2 * (1 - np.abs(t)**2.6)**.8 + .03; keel = -H * (1 - np.abs(t)**5 * .75); top = H * .38 + sheer * np.abs(t)**2.4
    for sd in (-1, 1):
        for k in range(strakes):
            a, b = k / strakes, (k + 1.12) / strakes; P = []
            for q, o in ((a, 0), (b, .022)):
                ang = q * np.pi / 2; P.append(np.stack([sd * (half * np.sin(min(ang, np.pi / 2 * 1.02))**.75 + o), keel + (top - keel) * q**1.25, t * L / 2], -1))
            P.append(P[1] - np.array([sd * .05, 0, 0])); P.append(P[0] - np.array([sd * .05, 0, 0])); v = np.concatenate(P); f, uv = [], []
            for i in range(n - 1):
                for j in range(4): m = (j + 1) % 4; f.append([j * n + i, j * n + i + 1, m * n + i + 1, m * n + i]); y0, y1 = k * .3 + j * .1, k * .3 + j * .1 + .12; x0, x1 = t[i] * L / 2, t[i + 1] * L / 2; uv.append([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])
            s.add(v, f, mat if k != strakes - 2 else 'paint_blue', uv)
        s.merge(sweep(np.stack([sd * half, top + .02, t * L / 2], -1), .05, 'timber', 8))
    s.merge(sweep(np.stack([t * 0, keel - .04, t * L / 2], -1), .07, 'timber_dark', 8)); return t, half, top
def boat():
    s = S(); t, half, top = hull(s, 5.0, 1.75, .62)
    for z in (-1.3, .1, 1.35): s.merge(B((1.62, .06, .32), 'timber', .5, .015), (0, .10, z))
    for sd in (-1, 1): s.merge(sweep([(sd * .25, .20, -1.6), (sd * .75, .34, .3), (sd * 1.15, .30, 1.9)], .028, 'timber', 7))
    s.merge(B((1.0, .05, 3.6), 'timber', .5, .01), (0, -.36, 0)); s.merge(sweep([(math.cos(a) * (.22 - a * .004), -.28 + a * .012, 1.7 + math.sin(a) * (.22 - a * .004)) for a in np.linspace(0, 19, 60)], .025, 'rope', 6)); return s, dict(ao_dist=.9, ground=False, splash=False)
def ship():
    s = S(); L = 15.0; t, half, top = hull(s, L, 4.3, 1.7, strakes=13, sheer=1.9, n=34); r = R(3)
    for i in range(3, 31): s.merge(B((half[i] * 2 * .97, .06, L / 33 * .96), 'timber', .7, .01, 0, i), (0, .32, t[i] * L / 2))
    # curling stern ornament and a bronze ram
    s.merge(sweep([(0, 1.8 + .9 * q + .5 * math.sin(q * 1.1), L / 2 - .15 + .55 * math.sin(q * 1.6) - q * .35) for q in np.linspace(0, 2.3, 20)], np.linspace(.22, .06, 20), 'timber_dark', 10)); s.merge(sweep([(0, 1.7 + 1.0 * q, -L / 2 + .12 - .3 * math.sin(q * 2)) for q in np.linspace(0, 1.4, 12)], np.linspace(.20, .09, 12), 'timber_dark', 10))
    s.merge(lathe([(.26, 0), (.24, .5), (.12, 1.1), (.03, 1.35)], 'bronze', 16), (0, -.35, -L / 2 + .75), 0, 1, -math.pi / 2)
    s.merge(sweep([(0, .2, -.6), (0, 4.5, -.6), (.02, 9.2, -.6)], [.17, .15, .09], 'timber', 12)); s.merge(sweep([(-3.9, 8.0, -.4), (0, 8.2, -.4), (3.9, 8.0, -.4)], [.05, .10, .05], 'timber', 10))
    X = np.linspace(-3.7, 3.7, 113); s.merge(sweep(np.stack([X, 7.66 + .035 * np.sin(X * 2.1), -.40 + 0 * X], -1), .165 + .040 * np.abs(np.sin(X * 2.97))**.6 + .012 * np.sin(X * 23), 'sail', 18, squash=1.15))
    for x in np.linspace(-3.17, 3.17, 7): s.merge(sweep([(x, 7.66 + .20 * math.cos(q), -.40 + .20 * math.sin(q)) for q in np.linspace(0, 6.28, 13)[:-1]], .022, 'rope', 6, closed=True))
    for x, y, z in ((-2.0, .75, -.6), (2.0, .75, -.6), (0, 2.5, -7.3), (0, 2.5, 7.2), (-1.9, .8, 2.4), (1.9, .8, 2.4)): s.merge(sweep([(0, 8.7, -.6), (x, y, z)], .018, 'rope', 5))
    for sd in (-1, 1):
        for i in range(8, 25, 2): x = half[i]; s.merge(lathe([(.03, .10), (.12, .09), (.34, .05), (.37, .02), (.37, 0)], 'bronze' if i % 4 else 'paint_blue', 24), (sd * (x + .05), top[i] - .12, t[i] * L / 2), 0, 1, 0, -sd * math.pi / 2)
        s.merge(sweep([(sd * 1.0, 2.2, 5.6), (sd * 1.75, .6, 6.0), (sd * 2.1, -1.2, 6.5)], [.05, .05, .06], 'timber', 8))
    for i in range(7): q = r.uniform(.5, .8); s.merge(B((q, q * .8, q), 'timber', .5, .02, 0, i), (r.uniform(-.9, .9), .35 + q * .4, r.uniform(1.0, 4.4)), r.uniform(0, 1)); 
    return s, dict(ao_dist=1.6, ground=False, splash=False, rays=20)
def amphora_shape():
    s = lathe([(.02, 0), (.07, .02), (.09, .08), (.17, .24), (.235, .44), (.245, .58), (.20, .72), (.10, .82), (.075, .92), (.085, 1.0), (.115, 1.03), (.11, 1.06), (.08, 1.05), (.055, .92)], 'terracotta', 28, caps=False)
    for sd in (-1, 1): s.merge(sweep([(sd * .075, .98, 0), (sd * .17, 1.0, 0), (sd * .21, .90, 0), (sd * .19, .74, 0)], .018, 'terracotta', 7))
    return s
def jars():
    s = S(); a = amphora_shape(); s.merge(a, (0, 0, 0), .3); s.merge(a, (.46, 0, .16), 1.9, .86); s.merge(a, (-.12, .20, .60), .4, .92, math.pi / 2 - .08); s.merge(lathe([(.18, 0), (.28, .12), (.36, .34), (.34, .52), (.26, .60), (.29, .65), (.25, .65), (.22, .58)], 'terracotta', 28, caps=False), (-.58, 0, .05)); return s, {}
def crates():
    s = S(); r = R(5)
    def crate(w, h, d, at, yaw):
        c = S(); n = 4
        for sd in (-1, 1):
            for i in range(n): c.merge(B((w, h / n - .012, .025), 'timber', .5, .006, 0, i), (0, (i + .5) * h / n, sd * d / 2)); c.merge(B((.025, h / n - .012, d), 'timber', .5, .006, 0, i + 9), (sd * w / 2, (i + .5) * h / n, 0))
        for x in (-1, 1):
            for z in (-1, 1): c.merge(B((.07, h + .02, .07), 'timber_dark', .5, .01), (x * w / 2, h / 2, z * d / 2))
        for i in range(n): c.merge(B((w / n - .012, .025, d), 'timber', .5, .006, 0, i + 20), (-w / 2 + (i + .5) * w / n, h, 0))
        s.merge(c, at, yaw)
    crate(.85, .62, .7, (0, 0, 0), .12); crate(.62, .5, .55, (.9, 0, .15), -.35); crate(.58, .46, .5, (.05, .64, -.02), .55); s.merge(lathe([(.24, 0), (.31, .18), (.335, .4), (.31, .62), (.24, .80), (.22, .78)], 'timber', 20), (-.85, 0, .1))
    for y in (.12, .4, .68): q = .335 - abs(y - .4) * .16; s.merge(lathe([(q - .005, y - .025), (q + .008, y), (q - .005, y + .025)], 'iron', 20, caps=False), (-.85, 0, .1))
    return s, {}
def netrack():
    s = S(); r = R(2)
    for x in (-2, 2):
        for z in (-.5, .5): s.merge(sweep([(x, 0, z), (x * 1.0, 2.35, z * .1)], [.065, .05], 'timber', 8))
    s.merge(sweep([(-2.4, 2.25, 0), (0, 2.21, 0), (2.4, 2.25, 0)], .055, 'timber', 8)); fn = lambda u, v: (-1.9 + 3.8 * u, 2.24 - v * (1.45 + .22 * np.sin(u * 9)), .10 * np.sin(u * 12 + v * 2) + .45 * v**2 + .10)
    for u in np.linspace(0, 1, 30): s.merge(sweep([fn(u + .02 * np.sin(v * 15), v) for v in np.linspace(0, 1, 9)], .0075, 'rope', 4))
    for v in np.linspace(0, 1, 14): s.merge(sweep([fn(u, v) for u in np.linspace(0, 1, 18)], .0075, 'rope', 4))
    for u in np.linspace(.04, .96, 11): p = fn(u, 1.0); s.merge(lathe([(.01, -.07), (.05, -.04), (.055, .03), (.01, .07)], 'terracotta', 10), p)
    s.merge(lathe([(.30, 0), (.36, .2), (.40, .40), (.37, .42), (.33, .2), (.27, .04), (.01, .03)], 'timber', 20), (1.4, 0, .9)); return s, dict(rays=16)
def stall():
    s = S(); W, D = 4.2, 2.8
    for x in (-1, 1):
        for z, h in ((-1, 2.9), (1, 2.45)): s.merge(sweep([(x * W / 2, 0, z * D / 2), (x * W / 2, h, z * D / 2)], .065, 'timber_dark', 8))
    for z, h in ((-1, 2.85), (1, 2.4)): s.merge(sweep([(-W / 2 - .2, h, z * D / 2), (W / 2 + .2, h, z * D / 2)], .05, 'timber_dark', 8))
    hang = lambda u, v: np.stack([(u - .5) * (W + .5), 2.93 - .47 * v - .20 * np.sin(np.pi * u) * np.sin(np.pi * v) - np.clip(v - .92, 0, 1) * 3.6 + .012 * np.sin(u * 40) * v, (v - .5) * (D + .55)], -1); s.merge(cloth(W, D, 'awning', nx=22, ny=16, hang=hang))
    for i in range(3): s.merge(B((W - .5, .05, .34), 'timber', .5, .012, 0, i), (0, .86, .55 + i * .35))
    s.merge(B((W - .6, .7, .06), 'timber', .5, .01), (0, .5, 1.42))
    for x in (-1.7, 0, 1.7): s.merge(B((.09, .86, .8), 'timber_dark', .5, .01), (x, .43, .9))
    r = R(8)
    for k in range(5):
        c = np.array([-1.5 + k * .75, .90, .88]); s.merge(lathe([(.18, 0), (.26, .10), (.27, .16), (.24, .16), (.17, .05), (.01, .05)], 'timber', 18), c)
        for j in range(16): a, q = r.uniform(0, 6.3), r.uniform(0, .17); s.merge(lathe([(.01, -.048), (.035, -.034), (.05, 0), (.035, .034), (.01, .048)], ['fruit_a', 'fruit_b', 'fruit_c', 'fruit_b', 'fruit_a'][k], 9), c + [math.cos(a) * q, .13 + r.uniform(0, .08) * (1 - q * 4), math.sin(a) * q])
    return s, {}
def lantern():
    s = S(); s.merge(lathe([(.17, 0), (.18, .12), (.11, .2), (.075, .3)], 'limestone', 16)); s.merge(sweep([(0, .2, 0), (0, 2.5, 0), (.04, 2.78, 0), (.20, 2.92, 0), (.40, 2.86, 0)], [.05, .042, .04, .034, .025], 'iron', 8)); c = np.array([.40, 2.40, 0]); s.merge(sweep([c + [0, .46, 0], c + [0, .30, 0]], .012, 'iron', 5)); s.merge(lathe([(.02, .32), (.13, .22), (.15, .19), (.13, .18)], 'bronze', 8, caps=False), c)
    for i in range(6): a = i * math.pi / 3; s.merge(sweep([c + [math.sin(a) * .115, .19, math.cos(a) * .115], c + [math.sin(a) * .095, -.12, math.cos(a) * .095]], .010, 'bronze', 5))
    s.merge(lathe([(.11, -.12), (.12, -.15), (.03, -.20), (.01, -.24)], 'bronze', 12), c); s.merge(lathe([(.075, -.11), (.095, .0), (.09, .17)], 'lamp', 12), c); return s, {}
def campkit():
    s = S(); s.merge(B((1.15, .50, .72), 'timber', .35, .03, .006, 2), (0, .26, 0)); lid = lathe([(.36, -.575), (.36, .575)], 'timber', 20, arc=.5); s.merge(lid, (0, .50, 0), 0, 1, 0, math.pi / 2)
    for x in (-.44, 0, .44): s.merge(B((.07, .52, .76), 'bronze', .4, .015), (x, .26, 0)); s.merge(sweep([(x, .5 + .372 * math.sin(a), .372 * math.cos(a)) for a in np.linspace(0, np.pi, 14)], .030, 'bronze', 6, squash=.4))
    s.merge(B((.16, .18, .05), 'bronze', .3, .02), (0, .46, .385)); s.merge(sweep([(math.cos(a) * .7 - 1.0, .12, .0 + math.sin(a) * .02) for a in (0, .3)], .1, 'timber', 6)) if 0 else None
    pk = B((.52, .66, .30), 'canvas', .12, .11, .02, 5, segs=4); s.merge(pk, (-.98, .34, .16), .35, 1, -.10); s.merge(B((.34, .26, .12), 'canvas', .12, .05, .01, 6, segs=3), (-.92, .26, .36), .35, 1, -.10)
    for x in (-.15, .15): s.merge(sweep([(-.98 + x * 1.0, .66, .30), (-.95 + x, .40, .36), (-.95 + x, .16, .34)], .018, 'leather', 5, squash=2))
    s.merge(sweep([(-1.30, .76, .10), (-.66, .76, .28)], .115, 'blanket', 14)); s.merge(sweep([(-1.32, .76, .095), (-1.34, .76, .09)], .05, 'leather', 10))
    s.merge(B((.34, .012, .25), 'paper', .2, .003), (.12, .875, .02), .35, 1, 0, .02); s.merge(lathe([(.035, 0), (.04, .012), (.01, .018)], 'wax', 14), (.12, .884, .02)); return s, {}
def pots():
    s = S(); r = R(3)
    for x, z, q in ((0, 0, 1.0), (.52, .16, .72), (-.42, .22, .6)): s.merge(lathe([(.16, 0), (.18, .04), (.24, .34), (.28, .38), (.28, .44), (.24, .44), (.21, .36), (.01, .34)], 'terracotta', 24), (x, 0, z), 0, q)
    return s, {}

NAMES = [n for n, f in list(globals().items()) if callable(f) and getattr(f, '__module__', '') == '__main__' and getattr(f, '__code__', None) and f.__code__.co_argcount == 0 and n not in ('S', 'start') and not n.endswith('_shape')]
args = sys.argv[sys.argv.index('--') + 1:]
if args == ['list']: print('NAMES', ' '.join(NAMES))
else:
    for n in args:
        s, kw = globals()[n](); kw.setdefault('rays', 28); o = to_object(s, n); t = export(o, n + '_lod0', **kw)
        if t > 2500: c = decimate(o, max(.22, 900 / t)); export(c, n + '_lod1', **{**kw, 'rays': 12})
