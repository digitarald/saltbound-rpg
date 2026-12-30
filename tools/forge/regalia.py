"""Forge arms and regalia fitted to the authored rig's rest pose.
Needs .build/forge/hero_{0,1}.obj (tools/forge/dump_rig.gd). Skeleton space:
+Y up, +Z front, +X the wearer's left. Each piece is bound to one bone."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from bl import *
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..'))
R = lambda s: np.random.default_rng(abs(s))
S = Shape

def body(i):
    v, f = [], []
    for line in open('%s/.build/forge/hero_%d.obj' % (ROOT, i)):
        k = line.split()
        if k and k[0] == 'v': v.append(tuple(map(float, k[1:])))
        elif k and k[0] == 'f': f.append(tuple(int(q) - 1 for q in k[1:]))
    return BVHTree.FromPolygons(v, f)
def snug(tree, y, a, off, zc=-.02):
    """Point on the torso at height y, bearing a (0 = front), pushed out by off."""
    d = Vector((math.sin(a), 0, math.cos(a))); hit = tree.ray_cast(Vector((0, y, zc)) + d * .24, -d)[0]
    p = np.array(hit) if hit else np.array([0, y, zc]) + np.array(d) * .13
    return p + np.array(d) * off
def grid(P, mat, closed=False, uv=None):
    """Quad surface from an (rows, cols, 3) array."""
    r, c = P.shape[:2]; s = S(); f = []; t = []
    for j in range(r - 1):
        for i in range(c if closed else c - 1):
            q = (i + 1) % c; f.append([j * c + i, j * c + q, (j + 1) * c + q, (j + 1) * c + i]); m = c if closed else c - 1; t.append([(i / m, j / (r - 1)), ((i + 1) / m, j / (r - 1)), ((i + 1) / m, (j + 1) / (r - 1)), (i / m, (j + 1) / (r - 1))])
    s.add(P.reshape(-1, 3), f, mat, t); return s
def thick(P, mat, w, closed=False):
    """Give an open shell real thickness and a rounded lip."""
    du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0); n = unit(np.cross(du, dv)); s = S(); Q = P + n * w; s.merge(grid(P[::-1], mat, closed)); s.merge(grid(Q, mat, closed)); r, c = P.shape[:2]
    for a, b in ((P[0], Q[0]), (Q[-1], P[-1])): s.merge(grid(np.stack([a, b]), mat, closed))
    if not closed:
        for a, b in ((Q[:, 0], P[:, 0]), (P[:, -1], Q[:, -1])): s.merge(grid(np.stack([a, b]), mat))
    return s
def ball(at, r, mat, n=12): return lathe([(.001, r)] + [(r * math.sin(a), r * math.cos(a)) for a in np.linspace(.3, math.pi - .3, 7)] + [(.001, -r)], mat, n, at=at)
def smooth_path(p, n):
    p = np.array(p, float); t = np.linspace(0, len(p) - 1, n); i = np.clip(t.astype(int), 0, len(p) - 2); f = (t - i)[:, None]; m = np.gradient(p, axis=0); a, b = p[i], p[i + 1]
    return a * (2 * f**3 - 3 * f**2 + 1) + m[i] * (f**3 - 2 * f**2 + f) + b * (3 * f**2 - 2 * f**3) + m[i + 1] * (f**3 - f**2)
def chain(path, mat='chain', link=.030, wire=.0052):
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]; n = int(d[-1] / (link * .72)); s = S()
    for k in range(n):
        u = (k + .5) / n * d[-1]; at = np.array([np.interp(u, d, path[:, q]) for q in range(3)]); ah = np.array([np.interp(min(u + .01, d[-1]), d, path[:, q]) for q in range(3)]); t = unit(ah - at + 1e-9); a = unit(np.cross(t, [.1, .3, .95])); b = np.cross(t, a); a, b = (a, b) if k % 2 else (b, a); th = np.linspace(0, 2 * np.pi, 11)[:-1]
        s.merge(sweep([at + t * math.cos(q) * link * .5 + a * math.sin(q) * link * .30 for q in th], wire, mat, 5, closed=True))
    return s

# ---------------------------------------------------------------- Thessa
def coral(s, at, d, length, rad, depth, rng, tips):
    n = 7 if depth else 5; p = [np.array(at, float)]; d = unit(np.array(d, float)); bend = rng.normal(0, .16, 3) + [0, .10, 0]
    for i in range(n): d = unit(d + bend * (.6 if depth else .9) + rng.normal(0, .07, 3)); p.append(p[-1] + d * length / n)
    radii = rad * np.linspace(1, .42, n + 1) * (1 + .10 * np.sin(np.arange(n + 1) * 2.3 + rng.uniform(0, 6))); s.merge(sweep(smooth_path(p, n * 2 + 1), np.interp(np.linspace(0, n, n * 2 + 1), range(n + 1), radii), 'coral', 9 if depth else 6))
    if depth == 0: tips.append((p[-1], rad * .62)); return
    for k in ([2, 4, 6] if depth > 1 else [3, 5]):
        side = unit(np.cross(d, rng.normal(0, 1, 3))) * [1, .6, .55]; coral(s, p[k], unit(p[k] - p[k - 1]) * .72 + side * .85 + [0, .22, 0], length * rng.uniform(.42, .60), radii[k] * .74, depth - 1, rng, tips)
    tips.append((p[-1], rad * .45))
def tide_crown():
    s = S(); A = np.linspace(-2.5, 2.5, 61); rows = []
    for v in np.linspace(0, 1, 7):
        peak = .022 + .052 * np.exp(-(A / .34)**2) + .012 * np.abs(np.cos(A * 5.5)); y = 1.692 + .022 * np.cos(A) * -.4 + v * peak; rr = 1.0 + .10 * v; rows.append(np.stack([np.sin(A) * .098 * rr, y + (1 - np.cos(A)) * .012, -.012 + np.cos(A) * .116 * rr], -1))
    s.merge(thick(np.array(rows), 'bronze', .006)); s.merge(ball((0, 1.742, .118), .016, 'pearl', 16)); rng = R(7); tips = []
    for sd in (-1, 1):
        coral(s, (sd * .080, 1.735, .010), (sd * .75, .85, -.05), .42, .021, 2, rng, tips); coral(s, (sd * .088, 1.715, -.045), (sd * .9, .30, -.55), .24, .015, 1, rng, tips)
    for p, r in tips: s.merge(ball(p, max(r, .0055), 'pearl', 7))
    return s, {}
def shell(at, w, h, mat, ribs=9, bulge=.35, lip=.004, tilt=0., yaw=0.):
    U, V = np.meshgrid(np.linspace(-1, 1, 41), np.linspace(0, 1, 13)); a = U * 1.05; r = V * (1 - .05 * np.cos(U * math.pi * ribs)**2 * V); x = np.sin(a) * r * w; y = -np.cos(a) * r * h; z = np.sin(np.clip(V, 0, 1) * 2.3) * bulge * w * np.cos(a * .8) + .035 * w * np.cos(U * math.pi * ribs) * V
    P = np.stack([x, y, z], -1); s = S(); s.merge(thick(P[:, ::-1], mat, lip)); o = S(); o.merge(s, at, yaw, 1, tilt); return o
def tide_gorget():
    t = body(1); s = S(); rows = []; A = np.linspace(0, 2 * np.pi, 73)[:-1]
    for v in np.linspace(0, 1, 9): y = 1.475 - .075 * v; rows.append([np.array([math.sin(a) * (.066 + .106 * v) * 1.22, y - .030 * v * math.cos(a) + .004 * abs(math.cos(a * 9)) * v, -.030 + math.cos(a) * (.076 + .110 * v)]) for a in A])
    s.merge(thick(np.array(rows), 'bronze', .005, True)); c = snug(t, 1.315, 0, .022); s.merge(shell(c + [0, .062, 0], .105, .125, 'nacre', 9, .32, .005)); s.merge(ball(c + [0, -.012, .040], .027, 'heart', 18))
    for sd in (-1, 1):
        path = [snug(t, y, a, .015) for y, a in zip(np.linspace(1.405, 1.075, 34), np.linspace(sd * 1.02, -sd * 1.35, 34))]; s.merge(chain(smooth_path(path, 90))); path = [snug(t, y, a, .010) for y, a in zip(np.linspace(1.10, 1.385, 30), np.linspace(-sd * 1.45, -sd * 2.9, 30))]; s.merge(chain(smooth_path(path, 70)))
    return s, {}
def pauldron(sd, mat, trim, x0=.128, y0=1.425, z0=-.052):
    s = S()
    for k in range(3):
        U, V = np.meshgrid(np.linspace(-1.75, 1.75, 45), np.linspace(0, 1, 11)); r = .092 - k * .008 + .022 * np.sin(V * 2.4) + .0045 * np.cos(U * 12) * V + .012 * V**3; L = (.112 - .010 * U**2) * (1 + .05 * np.cos(U * 12)); x = x0 - .025 + k * .048 + V * L; P = np.stack([sd * x, y0 + .004 + np.cos(U) * r, z0 + np.sin(U) * r], -1); s.merge(thick(P if sd < 0 else P[:, ::-1], mat if k % 2 == 0 else trim, .005))
    return s
def tide_pauldron_l(): return pauldron(1, 'nacre', 'bronze'), {}
def tide_pauldron_r(): return pauldron(-1, 'nacre', 'bronze'), {}
def drape(top, bottom, rx, rz, folds, depth, zc, mat, seed, front=0., rows=30, cols=144, bell=.85):
    A = np.linspace(0, 2 * np.pi, cols + 1); rng = R(seed); ph = rng.uniform(0, 6, 4); P = []
    for v in np.linspace(0, 1, rows):
        w = np.sin(A * folds + ph[0] + v * 1.1 * np.sin(A * 2 + ph[1])) * .62 + np.sin(A * (folds * 2 - 3) + ph[2] - v * 1.6) * .30 + np.sin(A * 5 + ph[3]) * .25; q = 1 + depth * w * v**.75; e = v**bell; hem = bottom + front * np.clip(np.cos(A), 0, 1)**2; y = top + (hem - top) * v; P.append(np.stack([np.sin(A) * (rx[0] + (rx[1] - rx[0]) * e) * q, y, zc + np.cos(A) * (rz[0] + (rz[1] - rz[0]) * e) * q], -1))
    return grid(np.array(P)[:, ::-1], mat)
def tide_skirt():
    s = drape(1.035, .015, (.150, .470), (.128, .500), 11, .17, -.030, 'peplos', 3, bell=.58); s.merge(drape(1.075, .62, (.152, .285), (.130, .262), 9, .15, -.030, 'peplos_over', 8, .14, 16)); t = body(1)
    s.merge(chain(np.array([[math.sin(a) * .172, 1.052 + .008 * math.sin(a * 3), -.030 + math.cos(a) * .150] for a in np.linspace(0, 2 * math.pi, 60)]), link=.034, wire=.006)); s.merge(shell((0, 1.082, .122), .055, .066, 'bronze', 7, .35, .004)); return s, {}
def tide_trident():
    s = S(); r = R(4); s.merge(sweep([(0, y, 0) for y in np.linspace(.70, -1.02, 14)], .0155, 'bronze', 12))
    for y in (.02, -.06, -.14, .10): s.merge(lathe([(.016, -.022), (.022, -.012), (.022, .012), (.016, .022)], 'chain', 14, at=(0, y, 0), caps=False))
    s.merge(lathe([(.001, .80), (.012, .76), (.026, .71), (.018, .68), (.016, .66)], 'bronze', 14)); s.merge(lathe([(.016, -.94), (.034, -.98), (.040, -1.02), (.030, -1.06), (.012, -1.08)], 'bronze', 18))
    def blade(p, w, l):
        q = []
        for k, v in enumerate(np.linspace(0, 1, 9)): ww = w * (.55 + 1.1 * math.sin(min(v * 2.2, 1.57)) if v < .3 else 1.55) * (1 - v)**.62; q.append([[p[0] - ww, p[1] - v * l, 0], [p[0], p[1] - v * l, w * .55 * (1 - v)], [p[0] + ww, p[1] - v * l, 0], [p[0], p[1] - v * l, -w * .55 * (1 - v)]])
        return grid(np.array(q)[:, ::-1], 'edge', True)
    for sd in (-1, 1): s.merge(sweep(smooth_path([(0, -1.03, 0), (sd * .085, -1.06, 0), (sd * .118, -1.13, 0), (sd * .098, -1.22, 0)], 12), np.linspace(.017, .012, 12), 'bronze', 9)); s.merge(blade((sd * .098, -1.20), .020, .24))
    s.merge(blade((0, -1.06), .025, .46)); tips = []
    for k in range(5): a = r.uniform(0, 6.3); coral(s, (math.sin(a) * .013, -.60 - k * .075, math.cos(a) * .013), (math.sin(a), -.4, math.cos(a)), .085, .0075, 1, r, tips)
    for p, q in tips: s.merge(ball(p, .0045, 'pearl', 6))
    return s, {}

# ---------------------------------------------------------- the Salt-woken
def drowned_helm():
    A = np.linspace(-math.pi, math.pi, 97)[:-1]; Y = np.r_[np.linspace(1.515, 1.735, 30), 1.735 + .125 * np.sin(np.linspace(0.06, math.pi / 2 - .03, 16))]; P = np.empty((len(Y), len(A), 3))
    for j, y in enumerate(Y):
        k = math.sqrt(max(1 - ((y - 1.735) / .127)**2, 0)) if y > 1.735 else 1 - .10 * math.sin((1.735 - y) / .22 * 2.4) + .16 * max((1.60 - y) / .085, 0)**2 * .6; front = np.exp(-(A / .32)**2) * .020 * np.clip((1.74 - y) / .1, 0, 1); ridge = .012 * np.exp(-(A / .06)**2) * (y > 1.70); P[j] = np.stack([np.sin(A) * .112 * k, np.full(len(A), y), .004 + np.cos(A) * .137 * k + front + ridge], -1)
    n = len(A); s = S(); f = []; hold = []
    for j in range(len(Y) - 1):
        for i in range(n):
            a, y = abs(A[i] + .033), (Y[j] + Y[j + 1]) / 2; eye = .13 < a < .66 and abs(y - 1.692 - .012 * (a - .4)) < .0185 - .022 * max(a - .48, 0); mouth = a < .10 + .25 * max(1.60 - y, 0) and y < 1.655
            if eye or mouth or (y < 1.535 and a < .5): continue
            q = (i + 1) % n; f.append([j * n + i, j * n + q, (j + 1) * n + q, (j + 1) * n + i])
    s.add(P.reshape(-1, 3), f, 'verdigris', [[(0, 0), (1, 0), (1, 1), (0, 1)]] * len(f)); o = to_object(s, 'helm'); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .007; m.offset = 1; b = o.modifiers.new('b', 'SUBSURF'); b.levels = 1; c = o.modifiers.new('c', 'DECIMATE'); c.ratio = .22; me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); s = S(); me.calc_loop_triangles(); s.add([(v.co.x, v.co.z, -v.co.y) for v in me.vertices], [list(p.vertices) for p in me.polygons], 'verdigris', [[(0, 0)] * len(p.vertices) for p in me.polygons]); bpy.data.objects.remove(o)
    r = R(2); base = lambda t: np.array([0, 1.735 + math.sin(t) * .140, .004 + math.cos(t) * .150]); T = np.linspace(.62, 3.5, 60)
    s.merge(sweep([base(t) for t in T[::3]], .013, 'verdigris', 8))
    for w in (-.010, .010):
        rows = [[base(t) * [1, 1, 1] + [w * (1 - .5 * v), 0, 0] + np.array([.012 * math.sin(k * 1.9 + v * 3) * v, math.sin(t), math.cos(t)]) * [1, (.118 + .030 * math.sin(k * .7) + .022 * r.random()) * v, (.118 + .030 * math.sin(k * .7)) * v] - [0, .05 * v * v * max(t - 1.6, 0), .02 * v * max(t - 1.6, 0)] for k, t in enumerate(T)] for v in np.linspace(0, 1, 6)]; s.merge(grid(np.array(rows) if w < 0 else np.array(rows)[:, ::-1], 'kelp'))
    s.merge(lathe([(.001, .105)] + [(.095 * math.sin(a), .105 * math.cos(a)) for a in np.linspace(.3, 2.7, 9)], 'void', 18, at=(0, 1.68, -.004)))
    for sd in (-1, 1): s.merge(ball((sd * .036, 1.694, .102), .0105, 'heart', 10))
    for k in range(16): a, y = r.uniform(-3, 3), r.uniform(1.55, 1.82); q = math.sqrt(max(1 - ((y - 1.735) / .127)**2, 0)) if y > 1.735 else .95; d = np.array([math.sin(a) * .118 * q, y, .004 + math.cos(a) * .143 * q]); (abs(a) > .75 or y > 1.76) and s.merge(lathe([(.012, 0), (.009, .009), (.004, .010), (.003, .006)], 'barnacle', 8), d, a, r.uniform(.7, 1.6), math.pi / 2 * .8)
    return s, {}
def drowned_shield():
    r_ = np.r_[np.linspace(0.004, .36, 34), .372, .385, .40, .405]; A = np.linspace(0, 2 * np.pi, 145)[:-1]; P = []
    for r in r_:
        h = .085 * (1 - (r / .36)**2.4) if r < .36 else .004; x, z = np.sin(A) * r, np.cos(A) * r; wave = .010 * np.clip(np.sin(A * 12 + (r - .29) * 60) * 2, -1, 1) * np.exp(-((r - .305) / .022)**2); arms = .013 * np.clip(np.cos(A * 8 + np.sin(r * 26) * 1.6) * 2.2 - .7, 0, 1) * np.exp(-((r - .15) / .075)**2); boss = .022 * np.exp(-(r / .055)**2) + .010 * np.exp(-((r - .245) / .006)**2) + (.016 if r > .36 else 0); P.append(np.stack([x, h + wave + arms + boss, z], -1))
    s = grid(np.array(P)[:, ::-1], 'verdigris', True); s.merge(lathe([(.405, .014), (.40, -.006), (.36, -.012), (.001, .055)], 'void', 40)); g = R(5)
    for k in range(26): a, q = g.uniform(0, 6.3), g.uniform(.1, .38); s.merge(lathe([(.017, 0), (.012, .013), (.006, .014), (.004, .008)], 'barnacle', 8), (math.sin(a) * q, .085 * (1 - (q / .36)**2.4) if q < .36 else .015, math.cos(a) * q), 0, g.uniform(.6, 1.7))
    # Strapped to the outside of the forearm, facing out and forward.
    o = S(); o.merge(s, (.58, 1.475, -.150), -.35, 1, -1.25); return o, {}
def drowned_skirt():
    s = S(); r = R(6)
    for layer, (n, l, rad) in enumerate(((18, .34, .172), (18, .25, .186))):
        for i in range(n):
            a = (i + layer * .5) * 2 * math.pi / n; w = 2 * math.pi * rad / n * .56; ll = l * r.uniform(.72, 1.05); P = np.array([[[u * w * (1 + .22 * v), -v * ll, .045 * v + .006 * math.cos(u * 1.5)] for u in np.linspace(-1, 1, 4)] for v in np.linspace(0, 1, 6)]); s.merge(thick(P[:, ::-1], 'leather', .005), (math.sin(a) * rad, 1.02, -.030 + math.cos(a) * rad * .86), a); s.merge(lathe([(.013, 0), (.010, .006), (.001, .008)], 'verdigris', 8), (math.sin(a) * (rad + .034), 1.02 - ll * .82, -.030 + math.cos(a) * (rad * .86 + .034)), a, 1, math.pi / 2)
    s.merge(drape(1.03, .10, (.150, .300), (.130, .300), 9, .22, -.030, 'shroud', 5)); s.merge(lathe([(.178, -.030), (.190, -.018), (.190, .018), (.178, .030)], 'verdigris', 40, caps=False), (0, 1.02, -.030)); return s, {}
def drowned_cuirass():
    t = body(0); s = S(); A = np.linspace(-math.pi, math.pi, 73)[:-1]; rows = []
    for y in np.linspace(1.045, 1.40, 24):
        row = []
        for a in A:
            p = snug(t, y, a, .012); c = np.array([0, y, -.02]); rad = np.linalg.norm(p - c); cap = .165 + .02 * abs(math.sin(a)); front = max(math.cos(a), 0); mus = .010 * front * math.exp(-((y - 1.315) / .040)**2) * math.exp(-((abs(a) - .42) / .26)**2) - .006 * front * math.exp(-(a / .05)**2) - .005 * front * sum(math.exp(-((y - q) / .008)**2) for q in (1.13, 1.18, 1.225)) * (abs(a) < .45); row.append(c + (p - c) / rad * (min(rad, cap) + mus))
        rows.append(row)
    P = np.array(rows)
    for k in range(3): P = (np.roll(P, 1, 1) + np.roll(P, -1, 1) + 2 * P) / 4; P[1:-1] = (P[:-2] + P[2:] + 2 * P[1:-1]) / 4
    s.merge(thick(P[:, :], 'verdigris', .007, True)); s.merge(pauldron(1, 'verdigris', 'leather', .150, 1.462, -.070)); s.merge(pauldron(-1, 'verdigris', 'leather', .150, 1.462, -.070)); return s, {}

# --------------------------------------------------------------- the hero
def hero_sword():
    """Celestial bronze xiphos in the original socket: blade along -Y."""
    s = S(); Y = np.linspace(-.115, -.80, 30); q = []
    for y in Y: v = (y + .115) / -.685; w = .021 + .0105 * math.sin(np.clip((v - .18) / .74, 0, 1) * math.pi)**1.2; w *= (1 - max(v - .80, 0) / .20)**.72 if v > .80 else 1; w = max(w, .0008); h = .0062 * (1 - v * .45) * min(w / .012, 1); q.append([[-w, y, 0], [-w * .60, y, h * .75], [-w * .13, y, h], [0, y, h * .52], [w * .13, y, h], [w * .60, y, h * .75], [w, y, 0], [w * .60, y, -h * .75], [w * .13, y, -h], [0, y, -h * .52], [-w * .13, y, -h], [-w * .60, y, -h * .75]])
    s.merge(grid(np.array(q)[:, ::-1], 'edge', True)); s.merge(thick(np.array([[[x, y, .0068] for x in np.linspace(-.0016, .0016, 3)] for y in np.linspace(-.15, -.56, 12)]), 'heart', -.0136))
    P = smooth_path([(-.092, -.128, 0), (-.060, -.104, 0), (0, -.098, 0), (.060, -.104, 0), (.092, -.128, 0)], 25); s.merge(sweep(P, .0105 + .0035 * np.abs(np.linspace(-1, 1, 25)), 'bronze', 12, squash=1.35))
    for sd in (-1, 1): s.merge(sweep([(sd * .092 + sd * math.sin(a) * .012 * (1 - a / 9), -.128 - .012 + math.cos(a) * .012 * (1 - a / 9), 0) for a in np.linspace(0, 6, 16)], np.linspace(.0095, .004, 16), 'bronze', 8))
    s.merge(shell((0, -.086, .012), .026, .036, 'bronze', 7, .3, .002)); s.merge(shell((0, -.086, -.012), .026, .036, 'bronze', 7, .3, .002, 0, math.pi)); s.merge(sweep([(0, y, 0) for y in np.linspace(-.095, .050, 10)], [.0135, .0145, .0155, .0165, .0168, .0165, .0158, .0148, .0140, .0135], 'leather', 14))
    s.merge(sweep([(math.sin(a) * .0168, -.088 + a * .00205, math.cos(a) * .0168) for a in np.linspace(0, 64, 180)], .0016, 'bronze', 5)); s.merge(lathe([(.014, .046), (.024, .056), (.029, .070), (.024, .084), (.012, .092), (.001, .094)], 'bronze', 20)); s.merge(ball((0, .070, .026), .008, 'heart', 12)); s.merge(ball((0, .070, -.026), .008, 'heart', 12)); return s, {'smooth': 30}
def hero_mantlepiece(i):
    s = S(); y, z = (1.468, -.055) if i == 0 else (1.428, -.045); hw = 1.0 if i == 0 else .90; pts = [(-.150 * hw, y - .012, .045), (-.170 * hw, y + .024, -.030), (-.125 * hw, y + .044, -.125), (0, y + .046, -.160), (.125 * hw, y + .044, -.125), (.170 * hw, y + .024, -.030), (.150 * hw, y - .012, .045)]; P = smooth_path(pts, 49)
    for k, (o, r) in enumerate(((0, .030), (-.026, .024))): s.merge(sweep(P + np.array([0, o, -.010 * k]) + np.stack([0 * P[:, 0], .005 * np.sin(np.arange(49) * .9 + k), 0 * P[:, 0]], -1), r * (1 - .35 * np.abs(np.linspace(-1, 1, 49))**3), 'cowl', 12, squash=.8))
    for sd in (-1, 1): c = np.array([sd * .150 * hw, y - .016, .058]); s.merge(lathe([(.030, 0), (.031, .006), (.024, .011), (.012, .009), (.001, .009)], 'bronze', 24), c, 0, 1, math.pi / 2 - .2); s.merge(ball(c + [0, 0, .010], .0085, 'heart', 12))
    path = smooth_path([(-.150 * hw, y - .020, .066), (-.07, y - .062, .112), (0, y - .078, .122), (.07, y - .062, .112), (.150 * hw, y - .020, .066)], 50); t = body(i)
    for p in path:   # rest on the tunic, whatever build is under it
        hit = t.ray_cast(Vector((p[0], p[1], .4)), Vector((0, 0, -1)))[0]
        if hit: p[2] = max(p[2], hit.z + .007)
    s.merge(chain(path, 'bronze', .016, .0026)); return s, {}
def hero_mantle_0(): return hero_mantlepiece(0)
def hero_mantle_1(): return hero_mantlepiece(1)

def drowned_spear():
    """A hoplite's dory: leaf point along -Y, bronze butt-spike behind."""
    s = S(); r = R(8); s.merge(sweep([(0, y, 0) for y in np.linspace(.62, -1.10, 16)], np.linspace(.0135, .0125, 16), 'leather', 10))
    for y in (-.98, -.52, -.05, .34): s.merge(lathe([(.014, -.030), (.0185, -.020), (.0185, .020), (.014, .030)], 'verdigris', 14, at=(0, y, 0), caps=False))
    s.merge(lathe([(.001, .80), (.010, .70), (.018, .635), (.0145, .60)], 'verdigris', 12)); s.merge(lathe([(.0135, -1.04), (.020, -1.08), (.016, -1.15), (.010, -1.19)], 'verdigris', 14)); q = []
    for v in np.linspace(0, 1, 18): w = .010 + .036 * math.sin(min(v * 1.35 + .10, 1) * math.pi)**1.1 if v < .62 else .046 * ((1 - v) / .38)**.80 * .86 + .0004; y = -1.17 - v * .40; h = .0085 * (1 - v * .7); q.append([[-w, y, 0], [-w * .28, y, h * .6], [0, y, h], [w * .28, y, h * .6], [w, y, 0], [w * .28, y, -h * .6], [0, y, -h], [-w * .28, y, -h * .6]])
    s.merge(grid(np.array(q)[:, ::-1], 'verdigris', True)); s.merge(ball((0, -1.115, .017), .009, 'heart', 10)); s.merge(ball((0, -1.115, -.017), .009, 'heart', 10))
    for k in range(9): a, y = r.uniform(0, 6.3), r.uniform(-.92, -.55); s.merge(sweep(smooth_path([(math.sin(a) * .012, y, math.cos(a) * .012), (math.sin(a) * .03, y + .05, math.cos(a) * .03), (math.sin(a + .6) * .026, y + .17 + .1 * r.random(), math.cos(a + .6) * .026)], 9), np.linspace(.006, .0016, 9), 'kelp', 5))
    return s, {}
def choir_halo():
    """Pipes of a drowned organ, fanned behind the shoulders of the singer."""
    s = S(); r = R(9)
    for k, a in enumerate(np.linspace(-1.12, 1.12, 11)):
        l = .56 + .20 * math.cos(a * 1.3) + .05 * (k % 2); d = np.array([math.sin(a), math.cos(a), -.20]); d /= np.linalg.norm(d); foot = np.array([math.sin(a) * .13, 1.36 + math.cos(a) * .05, -.215]); top = foot + d * l; rad = .021 - .0035 * abs(a)
        s.merge(sweep([foot + d * l * t for t in np.linspace(0, 1, 12)], [rad * (.72 + .28 * min(t * 5, 1)) * (1.30 if t > .97 else 1) for t in np.linspace(0, 1, 12)], 'verdigris', 12)); s.merge(ball(top, rad * .92, 'heart', 9)); m = foot + d * l * .34; s.merge(ball(m + np.array([0, 0, rad * .75]), rad * .50, 'void', 8))
    for q, w in ((.18, .013), (.34, .010)): s.merge(sweep(smooth_path([(math.sin(a) * (.13 + q), 1.36 + math.cos(a) * (.05 + q), -.215 - .2 * q) for a in np.linspace(-1.2, 1.2, 13)], 40), w, 'bronze', 8))
    s.merge(sweep(smooth_path([(-.155, 1.44, .02), (-.150, 1.47, -.10), (0, 1.475, -.165), (.150, 1.47, -.10), (.155, 1.44, .02), (.08, 1.385, .115), (0, 1.365, .135), (-.08, 1.385, .115), (-.155, 1.44, .02)], 60), .020, 'verdigris', 10))
    for k in range(20): a = r.uniform(-1.1, 1.1); q = r.uniform(.15, .5); s.merge(lathe([(.012, 0), (.009, .009), (.004, .010), (.003, .006)], 'barnacle', 8), (math.sin(a) * (.13 + q), 1.36 + math.cos(a) * (.05 + q), -.20 - .2 * q), 0, r.uniform(.8, 1.6), math.pi / 2)
    return s, {}
def reef(seed, spread, tall, stems):
    s = S(); r = R(seed); tips = []
    for k in range(stems):
        a = k * 2.4 + r.uniform(-.4, .4); q = spread * math.sqrt((k + .3) / stems); lean = np.array([math.sin(a) * .55 * q / spread, 1, math.cos(a) * .55 * q / spread]); coral(s, (math.sin(a) * q, -.25, math.cos(a) * q), tuple(lean / np.linalg.norm(lean)), tall * r.uniform(.55, 1) * (1 - .3 * q / spread), .085 * tall, 2, r, tips)
    for p, _ in tips: s.merge(ball(p, .030 * tall, 'pearl', 6))
    return s, {'ao_dist': .5}
def reef_a(): return reef(11, .75, .95, 6)
def reef_b(): return reef(12, .95, .62, 8)

NAMES = 'tide_crown tide_gorget tide_pauldron_l tide_pauldron_r tide_skirt tide_trident drowned_helm drowned_shield drowned_skirt drowned_cuirass hero_sword hero_mantle_0 hero_mantle_1 drowned_spear choir_halo reef_a reef_b'.split()
args = sys.argv[sys.argv.index('--') + 1:]
if args == ['list']: print('NAMES', ' '.join(NAMES))
else:
    start()
    for n in args: s, kw = globals()[n](); export(to_object(s, n), n, **{**dict(folder='regalia', ao_dist=.09, rays=28, base=0., ground=False, splash=False), **kw})
