"""Dresses the people of Nacre. Every villager is one skinned surface: a reshaped
head, clothes lofted over the licensed body, hair, headwear and a tool of trade.
  blender -b --factory-startup -P tools/forge/villagers.py -- <name>|list
Rest pose is the rig's T-pose in Godot axes: +Y up, +Z front, +X the wearer's left.
Needs build_people.sh to have run once; packed by villagers.gd."""
import sys, json, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bl import *
import meshio
from face import load, Face, blob
from noise3 import smoothstep
from cast import CAST
SKIN, CLOTH_A, CLOTH_B, HAIR, LEATHER, STRAW, WOOD, EYE, METAL, CLAY, NET, LINEN, GLOW = range(13)
PROP = 65           # one bone beyond the skeleton: whatever the hands hold
TAU = 2 * math.pi

class Body:
    def __init__(s, i):
        s.i = i; s.bones, s.parts = load(i); s.names = list(s.bones); s.F = Face(i, s.parts); f = s.parts['FaceAndNeck']
        s.pos = f['pos'].astype(float); s.W = np.zeros((len(s.pos), 65)); s.b = {k: np.array(v) for k, v in s.bones.items()}
        for k in range(f['span']): np.add.at(s.W, (np.arange(len(s.pos)), np.array([s.names.index(n) for n in f['binds']])[f['bones'][:, k]]), f['weights'][:, k])
        s.W /= np.maximum(s.W.sum(1, keepdims=True), 1e-9); g = lambda *k: s.W[:, [j for j, n in enumerate(s.names) if any(n.startswith(q) for q in k)]].sum(1)
        s.arm = g('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'); s.leg = g('thigh', 'calf', 'foot', 'ball'); s.skull = g('Head')
        s.neck = 1.535 if i == 0 else 1.492; s.hip = s.b['pelvis'][1] - .01; s.zc = -.022
        torso = (s.arm < .4) & (s.skull < .5); s.T = s.pos[torso]; s.T_a = np.arctan2(s.T[:, 0], s.T[:, 2] - s.zc); s.T_r = np.hypot(s.T[:, 0], s.T[:, 2] - s.zc)
    def torso(s, y, a, soft=.022, turn=.24):
        """Radius of the trunk at height y and bearing a, smoothed like cloth would."""
        y, a = np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float)); q = np.maximum(y.ravel(), s.hip - .02); d = (a.ravel()[:, None] - s.T_a[None] + math.pi) % TAU - math.pi
        w = np.exp(-((q[:, None] - s.T[None, :, 1]) / soft)**2 - (d / turn)**2) + 1e-12; return ((w * s.T_r[None]).sum(1) / w.sum(1)).reshape(y.shape)
    def limb(s, a, b, t, cols, pick, ease=0., soft=.018, turn=.34):
        """Tube around the line a-b through the body's own cross-sections."""
        a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); u = (b - a) / L; e = unit(np.cross(u, [0, 0, 1.]) if abs(u[2]) < .9 else np.cross(u, [0, 1., 0])); g = np.cross(u, e)
        p = s.pos[pick] - a; along = p @ u; x, y = p @ e, p @ g; ang = np.arctan2(y, x); rad = np.hypot(x, y); A = np.linspace(0, TAU, cols + 1); out = []
        for k, v in enumerate(np.asarray(t) * L):
            d = (A[:, None] - ang[None] + math.pi) % TAU - math.pi; w = np.exp(-((v - along[None]) / soft)**2 - (d / turn)**2) + 1e-12; r = (w * rad[None]).sum(1) / w.sum(1) + (ease[k] if np.ndim(ease) else ease)
            out.append(a + u * v + (np.cos(A) * r)[:, None] * e + (np.sin(A) * r)[:, None] * g)
        return np.array(out)
    def bind(s, p, k=10):
        """Weights borrowed from the nearest skin."""
        out = np.empty((len(p), 65))
        for i in range(0, len(p), 512):
            d = ((p[i:i + 512, None] - s.pos[None])**2).sum(-1); n = np.argpartition(d, k, 1)[:, :k]; q = np.take_along_axis(d, n, 1); w = 1 / (q + 2e-4)**1.5; w /= w.sum(1, keepdims=True); out[i:i + 512] = (s.W[n] * w[..., None]).sum(1)
        return out
    def one(s, n, bone): w = np.zeros((n, 66)); w[:, bone if isinstance(bone, int) else s.names.index(bone)] = 1; return w

class Figure:
    """Collects pieces that share one vertex format."""
    def __init__(s, body): s.B = body; s.parts = []
    def add(s, pos, nrm, uv, idx, zone, W, shade=1., hue=.5, loose=0., tag=''):
        n = len(pos); W = np.pad(W, ((0, 0), (0, 66 - W.shape[1]))); f = lambda v: np.broadcast_to(np.asarray(v, float).ravel() if np.ndim(v) else v, n)
        s.parts.append(dict(pos=np.asarray(pos, float), nrm=np.asarray(nrm, float), uv=np.asarray(uv, float), idx=np.asarray(idx, int).reshape(-1, 3), zone=np.broadcast_to(zone, n), W=W, shade=f(shade), hue=f(hue), loose=f(loose), tag=tag))
    def sheet(s, P, zone, W, center=None, tile=1., closed=False, **kw):
        """A grid of points facing away from its centre line."""
        r, c = P.shape[:2]; Q = np.concatenate([P[:, -2:-1], P, P[:, 1:2]], 1) if closed else P; du = np.gradient(Q, axis=1); du = du[:, 1:-1] if closed else du; dv = np.gradient(P, axis=0); n = unit(np.cross(dv, du)); mid = P.mean(1, keepdims=True) if center is None else center
        if (n * (P - mid)).sum() < 0: n = -n; flip = True
        else: flip = False
        us = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[r // 2], axis=0), axis=1))]; vs = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, 0], axis=0), axis=1))]; uv = np.stack(np.meshgrid(us, vs), -1) * tile
        i, j = np.meshgrid(np.arange(r - 1), np.arange(c - 1), indexing='ij'); a = (i * c + j).ravel(); b, d, e = a + 1, a + c, a + c + 1; t = np.stack([a, b, d, b, e, d], -1).reshape(-1, 3); t = t[:, ::-1] if flip else t
        flat = P.reshape(-1, 3); W = W(flat) if callable(W) else W; s.add(flat, n.reshape(-1, 3), uv.reshape(-1, 2), t, zone, W, **kw)
    def solid(s, shape, zone, W, smooth=50, **kw):
        """Hard-surface pieces from the shared modelling kit."""
        v = np.array(shape.v); tri, uv = [], []
        for f, t in zip(shape.f, shape.uv):
            t = t or [(0, 0)] * len(f)
            for k in range(1, len(f) - 1): tri.append([f[0], f[k], f[k + 1]]); uv.append([t[0], t[k], t[k + 1]])
        tri, uv = np.array(tri), np.array(uv, float); key = np.unique(v.round(5), axis=0, return_inverse=True)[1].reshape(-1); fn = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]]); keep = np.linalg.norm(fn, axis=1) > 1e-12; tri, uv, fn = tri[keep], uv[keep], fn[keep]; u = unit(fn); near = {}
        for k, t in enumerate(tri):
            for q in t: near.setdefault(key[q], []).append(k)
        lim = math.cos(math.radians(smooth)); N = np.array([[fn[[g for g in near[key[q]] if u[g] @ u[k] > lim]].sum(0) for q in t] for k, t in enumerate(tri)]); N = unit(N.reshape(-1, 3)); at = tri.ravel(); full = np.c_[v[at].round(5), N.round(2), uv.reshape(-1, 2).round(4)]; _, first, inv = np.unique(full, axis=0, return_index=True, return_inverse=True)
        p = v[at][first]; s.add(p, N[first], uv.reshape(-1, 2)[first], inv.reshape(-1, 3)[:, ::-1], zone, W(p) if callable(W) else s.B.one(len(p), W), **kw)

# ------------------------------------------------------------------- heads
def reshape(F, p, c):
    """Different bones under the same skin. Eyes stay where the lids expect them."""
    q = p.copy(); x, y, z = p.T; f = c.get('face', {}); front = smoothstep(.02, .085, z); nose = F.nose; g = lambda k: f.get(k, 0.)
    at = lambda cx, cy, cz, r: np.exp(-(((np.abs(x) - cx) / r[0])**2 + ((y - cy) / r[1])**2 + ((z - cz) / r[2])**2))
    tip = at(0, nose[1], nose[2], (.016, .015, .020)); ridge = at(0, nose[1] + .024, nose[2] - .014, (.010, .016, .016)); wing = at(.012, nose[1] - .004, nose[2] - .018, (.010, .011, .015))
    q[:, 2] += g('nose') * .012 * tip + g('hump') * .008 * ridge; q[:, 1] -= g('droop') * .008 * tip; q[:, 0] += np.sign(x) * wing * g('wide_nose') * .007
    jaw = smoothstep(F.lip + .012, F.chin + .012, y) * smoothstep(F.chin - .045, F.chin - .005, y) * smoothstep(-.06, .02, z); q[:, 0] *= 1 + jaw * g('jaw') * .16; chin = at(0, F.chin + .010, .085, (.024, .016, .03)); q[:, 1] -= chin * g('chin') * .010; q[:, 2] += chin * g('chin') * .006
    cheek = at(.044, F.lip + .018, .055, (.020, .022, .030)); q[:, 0] += np.sign(x) * cheek * g('cheek') * .010; q[:, 2] += cheek * g('cheek') * .007
    bone = at(.052, F.eye[1] - .024, .048, (.016, .012, .025)); q[:, 0] += np.sign(x) * bone * g('bone') * .007
    brow = at(.028, F.eye[1] + .021, .085, (.026, .009, .02)); q[:, 2] += brow * g('brow') * .006
    lips = at(0, F.lip, .098, (.024, .010, .016)); q[:, 2] += lips * g('lips') * .005
    crown = smoothstep(F.eye[1] + .03, F.top, y); q[:, 1] += crown * g('long') * .010
    return q

def head(G, c, detail):
    """The forged face and hands, thinned where nobody will look."""
    B = G.B; d = json.loads((meshio.DIR / f'skin_{B.i}.json').read_text())['surfaces'][0]; raw = (meshio.DIR / f'skin_{B.i}.bin').read_bytes(); get = lambda k, t, n: np.frombuffer(raw, t, d[k][1] // np.dtype(t).itemsize, d[k][0]).reshape(-1, n)
    pos = reshape(B.F, get('pos', '<f4', 3).astype(float), c); uv, bones, w, idx = get('uv', '<f4', 2), get('bones', '<i4', 4), get('weights', '<f4', 4), get('idx', '<i4', 3); names = B.parts['FaceAndNeck']['binds']; W = np.zeros((len(pos), 66))
    for k in range(4): np.add.at(W, (np.arange(len(pos)), np.array([B.names.index(n) for n in names])[bones[:, k]]), w[:, k])
    hand = np.abs(pos[:, 0]) > .3; F = B.F; near = np.zeros(len(pos)); m = np.c_[np.abs(pos[:, 0]), pos[:, 1:]]
    for at, r in ((F.eye, .024), (F.nose, .026), (np.array([0, F.lip, .095]), .028)): near = np.maximum(near, np.exp(-(((m - at) / r)**2).sum(1)))
    keep = np.where(hand, .30, .25 + .75 * near); back = (pos[:, 2] < .0) & ~hand; keep[back] *= .5
    if c.get('hat') or c.get('scarf'): keep[(pos[:, 1] > F.eye[1] + .06) & ~hand] = .02
    P, U, X, I = thin(pos, uv, W, idx, keep, detail); lo = I; n = normals(P, lo)
    wrist = np.argmin(np.abs(np.abs(P[:, 0]) - np.abs(P[:, 0][np.abs(P[:, 0]) > .3]).min())); G.wrist = U[wrist]; G.cuff = np.abs(P[:, 0][np.abs(P[:, 0]) > .3]).min()
    shade = np.where(np.abs(P[:, 0]) > .3, 1., np.interp(P[:, 1], [B.neck - .05, B.neck + .035], [.62, 1.])); G.add(P, n, U, I, SKIN, X, shade=shade, tag='head'); G.face = (P, n, I, X)
    # Globes: just the part the lids leave open.
    rings, seg = (7, 14) if detail > .5 else (3, 8); th = np.linspace(0, 1, rings + 1) * math.radians(72); ph = np.arange(seg + 1) * TAU / seg; T, H = np.meshgrid(th, ph, indexing='ij'); e = np.stack([np.sin(T) * np.cos(H), np.sin(T) * np.sin(H), np.cos(T)], -1)
    for sd in (1, -1):
        i, j = np.meshgrid(np.arange(rings), np.arange(seg), indexing='ij'); a = (i * (seg + 1) + j).ravel(); t = np.stack([a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1], -1).reshape(-1, 3); q = e.reshape(-1, 3); G.add(q * F.er * 1.004 + F.eye * [sd, 1, 1], q, q[:, :2] * .5 + .5, t, EYE, B.one(len(q), 'Head'))

def normals(p, idx):
    key = np.unique(p.round(5), axis=0, return_inverse=True)[1].reshape(-1); n = np.zeros((key.max() + 1, 3)); f = np.cross(p[idx[:, 2]] - p[idx[:, 0]], p[idx[:, 1]] - p[idx[:, 0]])
    for k in range(3): np.add.at(n, key[idx[:, k]], f)
    return unit(n[key])

def thin(pos, uv, W, idx, keep, ratio, extra=None):
    """Quadric collapse that respects UV seams, bindings and important places."""
    key, first, inv = np.unique(pos.round(5), axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); me = bpy.data.meshes.new('t'); tri = inv[idx][:, ::-1]; good = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2]); tri = tri[good]; me.from_pydata([tuple(map(float, q)) for q in pos[first]], [], [tuple(map(int, t)) for t in tri])
    layer = me.uv_layers.new(name='uv'); layer.data.foreach_set('uv', uv[idx[good][:, ::-1]].reshape(-1).astype(np.float32)); extras = []
    if extra is not None:
        for k in range(0, extra.shape[1], 2): l = me.uv_layers.new(name=f'x{k}'); l.data.foreach_set('uv', extra[idx[good][:, ::-1]][:, :, k:k + 2].reshape(-1).astype(np.float32))
    ob = bpy.data.objects.new('t', me); bpy.context.scene.collection.objects.link(ob); w = W[first]
    for b in range(66):
        g = ob.vertex_groups.new(name=str(b))
        for v in np.nonzero(w[:, b] > .004)[0]: g.add([int(v)], float(w[v, b]), 'REPLACE')
    m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = ratio
    if keep is not None:
        g = ob.vertex_groups.new(name='keep'); kv = keep[first]
        for v in range(len(kv)): g.add([v], float(1 - kv[v]), 'REPLACE')
        m.vertex_group = 'keep'; m.vertex_group_factor = 2.0
    dg = bpy.context.evaluated_depsgraph_get(); out = ob.evaluated_get(dg).to_mesh(); out.calc_loop_triangles(); n = len(out.vertices); P = np.empty(n * 3); out.vertices.foreach_get('co', P); P = P.reshape(-1, 3); X = np.zeros((n, 66))
    for v in out.vertices:
        for q in v.groups:
            if q.group < 66: X[v.index, q.group] = q.weight
    T = np.empty(len(out.loop_triangles) * 3, int); out.loop_triangles.foreach_get('loops', T); L = np.empty(len(out.loops), int); out.loops.foreach_get('vertex_index', L); data = []
    for l in out.uv_layers: a = np.empty(len(out.loops) * 2); l.data.foreach_get('uv', a); data.append(a.reshape(-1, 2))
    D = np.concatenate(data, 1); k = np.c_[L, np.round(D * 4096)].astype(np.int64); _, f, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); at = L[f]; I = inv.reshape(-1)[T].reshape(-1, 3)[:, ::-1]; bpy.data.objects.remove(ob); X = X[at]; X /= np.maximum(X.sum(1, keepdims=True), 1e-9)
    return (P[at], D[f][:, :2], X, I) if extra is None else (P[at], D[f][:, :2], X, I, D[f][:, 2:])

def hair(G, c):
    style = c.get('hair')
    if style is None: return
    B = G.B; h = B.parts[f'Hairstyle_{style}']; pos = h['pos'].astype(float); pos = pos + [0, B.F.top + (.030 if style == 0 else .001 if style == 3 else -.030) - pos[:, 1].max(), 0]; used = np.unique(h['idx']); m = np.full(len(pos), -1); m[used] = np.arange(len(used)); p = pos[used]; idx = m[h['idx']]
    if c.get('hat') or c.get('scarf'):   # what the headwear would crush is not there
        line = B.F.eye[1] + (.050 if c.get('hat') else .035); drop = (p[idx][:, :, 1].min(1) > line); idx = idx[~drop]
    q = p[idx]; idx = idx[~((q[:, :, 1].min(1) < B.F.eye[1] + .046) & (np.abs(q[:, :, 0]).min(1) < .058) & (q[:, :, 2].max(1) > .055))]
    n = normals(p, idx); s = np.clip((p[:, 1] - p[:, 1].min()) / max(np.ptp(p[:, 1]), .01), 0, 1); G.add(p, n, h['uv'][used], idx, HAIR, B.one(len(p), 'Head'), shade=.55 + .45 * s**.6, hue=np.sin(p[:, 0] * 160) * .2 + .5)

def locks(G, c):
    """Loose hair to the small of the back: ropes of it, never a sheet."""
    B = G.B; g = G.g; rng = np.random.default_rng(9); back = B.names.index('spine_03'); skull = B.names.index('Head'); top = B.neck + .095
    def bind(p): W = np.zeros((len(p), 65)); t = smoothstep(B.neck + .06, B.neck - .05, p[:, 1]); W[:, skull] = 1 - t; W[:, back] = t; return W
    for k in range(38):
        a = math.pi + (k / 37 - .5) * 3.3 + rng.normal() * .03; end = B.neck - .20 - .15 * max(math.cos((a - math.pi) * .8), 0) - rng.random() * .07; y = np.linspace(top, end, 15); t = np.linspace(0, 1, 15)
        b = a + .13 * t * np.sin(rng.uniform(0, TAU) + y * 24); low = smoothstep(B.neck + .03, B.neck - .05, y); r = (.076 + .012 * t) * (1 - low) + (g.r(np.minimum(y, B.neck - .02), b) + .011) * low + (k * 7 % 3) * .006
        path = np.stack([np.sin(b) * r, y, B.zc + np.cos(b) * r - .008 * (1 - low)], -1); G.solid(sweep(path, np.interp(t, [0, .2, .75, 1], [.012, .0155, .012, .002]), 'x', 7, squash=.7), HAIR, bind, smooth=80, shade=.62 + .38 * rng.random(), hue=rng.random())

def brows(G, c):
    B = G.B; f = B.parts['Eyebrows']; pos = f['pos'].astype(float); P, U, X, I = thin(pos, f['uv'], B.one(len(pos), 'Head'), f['idx'], None, .10); young = c.get('head', 1.) > 1.1; m = P[:, 1].mean() + (np.abs(P[:, 0]) - .03) * -.12; P[:, 1] = m + (P[:, 1] - m) * (.45 if young else .62 if B.i else .85) + .005 * young; P = reshape(B.F, P, c) + [0, 0, .0012]; G.add(P, normals(P, I), np.c_[P[:, 0] * 14, P[:, 1] * 5], I, HAIR, X, shade=.8)

def beard(G, c):
    size = c.get('beard', 0)
    if not size: return
    B = G.B; F = B.F; P, n, I, X = G.face; ax = np.abs(P[:, 0]); y, z = P[:, 1], P[:, 2]; cheek = np.interp(ax, [0, .02, .045, .07], [F.lip - .010, F.lip + .004, F.lip + .018, F.eye[1] - .01]); m = smoothstep(.006, -.006, y - cheek) * smoothstep(F.chin - .040, F.chin - .012, y) * smoothstep(-.002, .022, z)
    tash = np.exp(-((y - (F.lip + .0135)) / .0065)**2) * smoothstep(.034, .022, ax) * (z > .07); m = np.maximum(m, tash * .9); m *= 1 - np.exp(-((y - F.lip) / .0075)**2 - (ax / .024)**2) * .98
    t = I[m[I].min(1) > .10]; used = np.unique(t); k = np.full(len(P), -1); k[used] = np.arange(len(used)); p = P[used]; mm = m[used]; lump = gnoise(p * [1, .35, 1], .011, 3, 2) * .5 + .5; low = smoothstep(F.lip, F.chin - .01, p[:, 1]); q = p + n[used] * (.002 + mm * (.006 + .006 * lump))[:, None] * min(size + .3, 1.2); q[:, 1] -= low * mm * size * (.045 + .02 * lump); q[:, 2] += low * mm * size * .012; q[:, 0] *= 1 - low * mm * size * .12
    G.add(q, normals(q, k[t]), np.c_[p[:, 0] * 14, p[:, 1] * 5], k[t], HAIR, X[used], shade=.62 + .38 * lump, hue=lump)

# ----------------------------------------------------------------- clothes
def skirt_weights(B):
    """Cloth below the hips hangs between two legs and follows both."""
    knee = B.b['calf_l'][1]; L, R, CL, CR, PV = (B.names.index(k) for k in ('thigh_l', 'thigh_r', 'calf_l', 'calf_r', 'pelvis'))
    def go(p):
        W = B.bind(p); y = p[:, 1]; t = smoothstep(B.hip + .02, B.hip - .12, y); left = smoothstep(-.11, .11, p[:, 0]); front = smoothstep(-.16, .08, p[:, 2]); low = smoothstep(knee + .06, knee - .16, y) * .85; follow = t * (.52 + .40 * front * smoothstep(B.hip, knee + .1, y)); follow = np.maximum(follow, low * .9)
        S = np.zeros_like(W); S[:, PV] = 1 - follow; S[:, L] = follow * left * (1 - low); S[:, R] = follow * (1 - left) * (1 - low); S[:, CL] = follow * left * low; S[:, CR] = follow * (1 - left) * low
        return W * (1 - t[:, None]) + S * t[:, None]
    return go

class Garment:
    """One radius function shared by a tunic and everything worn over it."""
    def __init__(s, B, c, seed):
        s.B = B; s.c = c; r = np.random.default_rng(seed); s.ph = r.uniform(0, TAU, 8); s.hem = c.get('hem', .5); s.flare = c.get('flare', .16); s.belt = c.get('belt', B.hip + .15); s.ease = c.get('ease', .014); s.drop = c.get('neck', .055); s.folds = c.get('folds', 9); s.deep = c.get('deep', .11); s.girth = c.get('girth', 0.)
    def top(s, a): return s.B.neck + .012 - s.drop * np.clip(np.cos(a), 0, 1)**3 - .012 * np.abs(np.sin(a))**2
    def wave(s, y, a):
        f, p = s.folds, s.ph; t = np.clip((s.B.hip + .1 - y) / (s.B.hip + .1 - s.hem + 1e-6), 0, 1); return np.sin(a * f + p[0] + 1.3 * t * np.sin(a * 2 + p[1])) * .60 + np.sin(a * (f * 2 - 3) + p[2] - t * 1.4) * .28 + np.sin(a * 4 + p[3]) * .26
    def r(s, y, a, off=0.):
        B = s.B; base = B.torso(y, a, .030, .30); down = np.clip(B.hip + .02 - y, 0, None); belly = s.girth * np.exp(-((y - (B.hip + .12)) / .13)**2) * (.35 + .65 * np.clip(np.cos(a), 0, 1)); e = s.ease * np.interp(y, [B.neck - .10, B.neck - .02], [1, .35]); r = base + e + belly + off
        if s.belt: b = (y - s.belt); r = r + .016 * np.exp(-((b - .055) / .035)**2) - .008 * np.exp(-(b / .018)**2) + .0045 * np.sin(a * 26 + s.ph[4]) * np.exp(-(np.abs(b) / .06)**1.2)
        t = down / max(B.hip - s.hem, .05); r = r + s.flare * down * (.75 + .25 * np.cos(a * 2 + s.ph[6])); chest = .0035 * np.sin(a * 7 + s.ph[5] + y * 21) * np.interp(y, [B.hip, B.neck - .08, B.neck], [1, 1, 0]); return r * (1 + s.deep * s.wave(y, a) * np.clip(t, 0, 1.1)**.8 * .62) + chest
    def at(s, y, a, off=0.): r = s.r(y, a, off); return np.stack([np.sin(a) * r, y, s.B.zc + np.cos(a) * r], -1)

def tunic(G, c, seed, rows=30, cols=52):
    B = G.B; g = Garment(B, c, seed); A = np.linspace(-math.pi, math.pi, cols + 1); v = np.linspace(0, 1, rows); v = np.where(v < .4, v * .75, .3 + (v - .4) * .7 / .6); Y = g.top(A)[None] + (g.hem + .014 * np.sin(A * 3 + g.ph[7]) - g.top(A))[None] * v[:, None]; AA = np.broadcast_to(A, Y.shape); P = g.at(Y, AA); lip = P[-1:] * [.94, 1, .94] + [0, .012, 0]; P = np.concatenate([P, lip]); w = g.wave(Y, AA); t = np.clip((B.hip + .05 - Y) / .4, 0, 1)
    shade = np.concatenate([np.clip(.92 + .16 * w * (.25 + t), .45, 1) * np.interp(Y, [g.hem, g.hem + .1], [.86, 1]) * (1 - .22 * np.exp(-((Y - g.belt + .02) / .03)**2) if g.belt else 1), np.full((1, cols + 1), .4)]); loose = np.concatenate([np.clip((B.hip - Y) / max(B.hip - g.hem, .1), 0, 1), np.ones((1, cols + 1))])
    yy = np.linspace(B.neck + .030, B.neck - .20, 9)[:, None] * np.ones((1, 29)); aa = np.linspace(-math.pi, math.pi, 29)[None] * np.ones((9, 1)); Q = g.at(yy, aa); rr = B.torso(yy, aa, .022, .25) - .002 - np.linspace(.006, 0, 9)[:, None]; Q = np.stack([np.sin(aa) * rr, yy, B.zc + np.cos(aa) * rr], -1); k0 = len(G.parts); G.sheet(Q, SKIN, B.bind, np.array([0, 0, B.zc]) + Q * [0, 1, 0], closed=True, shade=np.repeat(np.linspace(.85, .62, 9), 29)); G.parts[k0]['uv'] = np.broadcast_to(G.wrist, (len(G.parts[k0]['pos']), 2))
    G.sheet(P, c.get('zone', CLOTH_A), skirt_weights(B), np.array([0, 0, B.zc]) + P * [0, 1, 0], closed=True, shade=shade, loose=loose); G.g = g; lace = c.get('trim')
    if lace is not None:   # a woven border just above the hem
        y = np.linspace(g.hem + .035, g.hem + .075, 3); Q = g.at(*np.broadcast_arrays(y[:, None], A[None]), .004); G.sheet(Q, lace, skirt_weights(B), np.array([0, 0, B.zc]) + Q * [0, 1, 0], closed=True, loose=.9)
    if g.belt and c.get('sash') is not None:
        y = g.belt + np.linspace(.022, -.022, 4); Q = g.at(*np.broadcast_arrays(y[:, None], A[None]), np.array([-.002, .009, .009, -.002])[:, None]); G.sheet(Q, c['sash'], B.bind, np.array([0, 0, B.zc]) + Q * [0, 1, 0], closed=True, shade=.95)
        if c['sash'] != LEATHER:
            for k in (-1, 1): a = .85 + .05 * k; yy = np.linspace(g.belt, g.belt - .26 - .05 * k, 8); q = np.stack([g.at(yy, np.full(8, a + dx), .012 + .010 * np.sin(np.linspace(0, 3, 8))) for dx in (-.09, 0, .09)], 1); G.sheet(q, c['sash'], skirt_weights(B), np.array([0, 0, B.zc]) + q * [0, 1, 0], loose=np.repeat(np.linspace(0, 1, 8), 3))
    return g

def sleeves(G, c, seed, cols=16):
    """long 0..1 from shoulder to wrist; the forearm shows below the cuff."""
    B = G.B; far = c.get('sleeve', .5); wide = c.get('sleeve_wide', .022); r = np.random.default_rng(seed); pick = B.arm + B.W[:, [B.names.index('clavicle_l'), B.names.index('clavicle_r')]].sum(1) > .3
    for sd, k in ((1, '_l'), (-1, '_r')):
        a, h = B.b['upperarm' + k], B.b['hand' + k]; mine = pick & (B.pos[:, 0] * sd > 0); L = np.linalg.norm(h - a)
        if far > 0:
            t = np.linspace(-.10, far, 14 if far > .3 else 7); ph = r.uniform(0, TAU, 3); u = np.clip(t / far, 0, 1); ease = .008 + wide * u**1.4 + .005 * np.sin(t * L * 85 + ph[0]) * np.clip(u * 3, 0, 1) * (.4 if wide > .03 else 1.) - .034 * np.clip((.075 - t) / .175, 0, 1)**1.2; P = B.limb(a, h, t, cols, mine, ease, .026); fold = np.sin(np.linspace(0, TAU, cols + 1) * 5 + ph[1])[None] * (.0025 + wide * .16 * u[:, None]); mid = a + (h - a) * t[:, None]; P = P + unit(P - mid[:, None]) * fold[..., None]
            P[:, :, 1] -= (np.maximum(wide - .03, 0) * 1.6 * u**2)[:, None] * (P[:, :, 1] < mid[:, None, 1]); lip = mid[-1] + (P[-1:] - mid[-1]) * .86 - (h - a) / L * .012; shade = np.concatenate([np.clip(.94 + fold * 26, .6, 1), np.full((1, cols + 1), .4)]); G.sheet(np.concatenate([P, lip]), c.get('sleeve_zone', c.get('zone', CLOTH_A)), B.bind, np.concatenate([mid, mid[-1:]])[:, None], closed=True, shade=shade)
        if far < .97:
            reach = .97 if c.get('mittens') else 1.04; t = np.linspace(max(far - .07, 0), reach, 9 if far > .4 else 14); P = B.limb(a, h, t, 12, mine, -.0005, .014); mid = a + (h - a) * t[:, None]; n = P.size // 3; k0 = len(G.parts); G.sheet(P, SKIN, B.bind, mid[:, None], closed=True, shade=np.repeat(np.interp(t, [far - .02, far + .05], [.55, 1]), 13)); G.parts[k0]['uv'] = np.broadcast_to(G.wrist, (n, 2))

def palms(G):
    """The licensed hands are fingers only; the palm is inside the glove."""
    B = G.B; f = next(v for q, v in B.parts.items() if q.endswith('Ranger_Arms')); pos = f['pos'].astype(float); W = np.zeros((len(pos), 66)); names = [B.names.index(n) for n in f['binds']]
    for q in range(f['span']): np.add.at(W, (np.arange(len(pos)), np.array(names)[f['bones'][:, q]]), f['weights'][:, q])
    idx = f['idx'][np.abs(pos[f['idx']][:, :, 0]).min(1) > B.b['hand_l'][0] - .012]; P, U, X, I = thin(pos, f['uv'], W, idx, None, .34); G.add(P, normals(P, I), np.broadcast_to(G.wrist, (len(P), 2)), I, SKIN, X)

def mittens(G):
    """Knitted, red, and gone back for. The fingers inside are left out."""
    B = G.B; P = G.parts[0]; keep = np.abs(P['pos'][P['idx']][:, :, 0]).min(1) < .3; P['idx'] = P['idx'][keep]
    for sd, k in ((1, '_l'), (-1, '_r')):
        h = B.b['hand' + k]; m = B.b['middle_01' + k]; f = lambda x, y=0, z=0: np.array([h[0] + sd * x, h[1] - .004 + y, h[2] + .006 + z]); W = lambda p: B.one(len(p), 'hand' + k)
        path = [f(-.045), f(-.02), f(.0), f(.03), f(.07), f(.115), f(.150), f(.172)]; G.solid(sweep(path, [.036, .039, .033, .040, .046, .044, .034, .010], 'x', 12, squash=1.0), CLOTH_B, W, smooth=80); G.solid(sweep([f(.03, -.004, .022), f(.055, -.006, .050), f(.085, -.008, .066), f(.100, -.008, .070)], [.017, .019, .016, .005], 'x', 8), CLOTH_B, W, smooth=80)

def legs(G, c):
    B = G.B; zone = c.get('hose'); boots = c.get('boots', .13); top = min(G.g.hem + .07, B.hip - .05); low = max(boots - .045, .06); ease = .012 if zone is not None else 0.
    for sd, k in ((1, '_l'), (-1, '_r')):
        a = B.b['thigh' + k].copy(); b = B.b['foot' + k].copy(); a[2] = b[2] = -.045; a[0] = b[0] = a[0] + sd * .010; mine = (B.leg > .5) & (B.pos[:, 0] * sd > 0) & (B.W[:, B.names.index('ball' + k)] < .5); L = a[1] - b[1]; t = np.linspace((a[1] - top) / L, (a[1] - low) / L, 12); e = ease + (.006 * np.sin(t * 38) if zone is not None else 0) * np.ones(12); P = B.limb(a, b, t, 12, mine, e - .022 * np.clip(1 - (t - t[0]) * L / .09, 0, 1), .024); mid = a + (b - a) * t[:, None]; k0 = len(G.parts); G.sheet(P, SKIN if zone is None else zone, B.bind, mid[:, None], closed=True, shade=np.repeat(np.interp(t, [t[0], t[0] + .25], [.45, 1]), 13))
        if zone is None: G.parts[k0]['uv'] = np.broadcast_to(G.wrist, (P.size // 3, 2))
    f = next(v for q, v in B.parts.items() if 'Feet' in q); pos = f['pos'].astype(float); used = np.unique(f['idx']); names = [B.names.index(n) for n in f['binds']]; W = np.zeros((len(pos), 66))
    for q in range(f['span']): np.add.at(W, (np.arange(len(pos)), np.array(names)[f['bones'][:, q]]), f['weights'][:, q])
    idx = f['idx'][pos[f['idx']][:, :, 1].max(1) < boots]; idx = np.asarray(idx); P, U, X, I = thin(pos, f['uv'], W, idx, None, .16 if boots > .3 else .22); I = I[:, :]; n = normals(P, I); out = (n * (P - [0, .05, 0]) * [1, 0, 0]).sum(); G.add(P, n, U, I, LEATHER, X, shade=np.clip(.6 + P[:, 1] * 5, .5, 1), hue=.4)

def apron(G, c):
    a = np.linspace(-1, 1, 15); g = G.g; B = G.B; bib = c['apron'] == 'bib'; y0 = B.neck - .13 if bib else g.belt + .02; y1 = max(g.hem + .06, .50); v = np.linspace(0, 1, 16); Y = y0 + (y1 - y0) * v; half = np.interp(Y, [y1, g.belt - .05, g.belt + .02, y0 + .001], [1.05, 1.0, .95, .52 if bib else .95]); P = np.stack([g.at(np.full(15, y), a * h, .010 + .004 * np.cos(a * 9)) for y, h in zip(Y, half)]); shade = np.clip(.95 + .10 * np.cos(a * 9), 0, 1)[None] * np.ones((16, 1))
    G.sheet(P, c.get('apron_zone', LINEN), skirt_weights(B), np.array([0, 0, B.zc]) + P * [0, 1, 0], shade=shade, loose=np.repeat(np.clip((B.hip - Y) / .4, 0, .8), 15))
    A = np.linspace(-math.pi, math.pi, 41); Q = np.stack([g.at(np.full(41, g.belt + dy), A, o) for dy, o in ((.010, .004), (.004, .014), (-.006, .014), (-.012, .004))]); G.sheet(Q, c.get('apron_zone', LINEN), B.bind, np.array([0, 0, B.zc]) + Q * [0, 1, 0], closed=True)
    if bib:
        for sd in (-1, 1): p = [g.at(np.array(y), np.array(q * sd), .012) for y, q in ((y0 + .005, .50), (B.neck - .06, .75), (B.neck - .015, 1.25), (B.neck - .02, 1.9), (B.neck - .10, 2.5))]; G.solid(sweep(p, .008, 'x', 5, squash=2.2), c.get('apron_zone', LINEN), B.bind)

def wrap(G, c):
    """A long cloth over the left shoulder, across the back and round the hip."""
    B = G.B; g = G.g; A = np.linspace(-math.pi, math.pi, 57); v = np.linspace(-1, 1, 11); mid = B.hip + .27 + .235 * np.sin(A + .35); half = .105 + .03 * np.sin(A * 1. - 1.); Y = np.minimum(mid[None] + v[:, None] * half[None], g.top(A)[None] - .004); AA = np.broadcast_to(A, Y.shape); f = np.sin(v[:, None] * 8.5 + A[None] * 2.2 + 1.) * .6 + np.sin(v[:, None] * 15 - A[None] * 3) * .4; P = g.at(Y, AA, .022 + .010 * f + .006 * (1 - v[:, None]**2)); P[0] = g.at(Y[0], A, .002); P[-1] = g.at(Y[-1], A, .002)
    G.sheet(P, c.get('wrap', CLOTH_B), B.bind, np.array([0, 0, B.zc]) + P * [0, 1, 0], closed=True, shade=np.clip(.86 + .20 * f, .4, 1))
    A2 = np.linspace(-2.3, 1.4, 41); y1 = np.interp(A2, [-2.3, 0, 1.4], [B.hip - .30, B.hip - .38, B.hip - .08]); v = np.linspace(0, 1, 12); Y = (B.hip + .13) + (y1 - B.hip - .13)[None] * v[:, None]; f = np.sin(A2[None] * 6 + v[:, None] * 5) * .6 + np.sin(A2[None] * 13 - v[:, None] * 3) * .3; P = g.at(Y, np.broadcast_to(A2, Y.shape), .020 + .010 * f * v[:, None]); G.sheet(P, c.get('wrap', CLOTH_B), skirt_weights(B), np.array([0, 0, B.zc]) + P * [0, 1, 0], shade=np.clip(.88 + .2 * f, .45, 1), loose=np.clip((B.hip - Y) / .5, 0, .8))

def shawl(G, c):
    B = G.B; g = G.g; A = np.linspace(.32, TAU - .32, 45); back = np.clip(-np.cos(A), 0, 1); y1 = B.neck - .20 - .15 * back**2; v = np.linspace(0, 1, 9); Y = (g.top(A) + .004)[None] * (1 - v[:, None]) + y1[None] * v[:, None]; f = np.sin(A[None] * 8 + v[:, None] * 3) * v[:, None]; P = g.at(Y, np.broadcast_to(A, Y.shape), .014 + .010 * f + .016 * np.sin(v[:, None] * 3)); G.sheet(P, c['shawl'], B.bind, np.array([0, 0, B.zc]) + P * [0, 1, 0], shade=np.clip(.9 + .18 * f, .5, 1), tile=1.)
    for sd in (-1, 1): yy = np.linspace(B.neck - .08, B.hip + .10, 10); q = np.stack([g.at(yy, np.full(10, sd * (.30 + w)), .016 + .008 * np.sin(yy * 30 + w * 20)) for w in (-.13, -.04, .05, .14)], 1); G.sheet(q, c['shawl'], B.bind, np.array([0, 0, B.zc]) + q * [0, 1, 0], shade=.95, loose=np.repeat(np.linspace(0, .5, 10), 4))

def beads(G):
    """A leather cord and one clay bead for every summer at camp."""
    B = G.B; chest = B.names.index('spine_03'); cord = []
    for a in np.linspace(0, TAU, 33)[:-1]: y = B.neck - .030 - .040 * math.cos(a); r = float(np.ravel(B.torso(np.array([y]), np.array([a]), .022, .25))[0]) + .007; cord.append((math.sin(a) * r, y, B.zc + math.cos(a) * r))
    G.solid(sweep(cord, .0028, 'x', 5, True), LEATHER, chest)
    for k in range(-3, 4):
        x, y, z = cord[k % 32]; G.solid(lathe([(.001, .0085), (.0075, .007), (.0100, 0), (.0075, -.007), (.001, -.0085)], 'x', 9, at=(x, y - .003, z + .003)), (CLAY, CLOTH_B, LINEN, CLOTH_A)[k % 4], chest)

# ---------------------------------------------------------------- headwear
def skull_radius(G, dirs, center, soft=.20):
    B = G.B; p = B.pos[B.skull > .7]; p = p[p[:, 1] > B.F.chin + .03]; d = p - center; r = np.linalg.norm(d, axis=1); u = d / r[:, None]; w = np.exp((dirs.reshape(-1, 3) @ u.T - 1) / soft**2 * 2); return ((w * r).sum(1) / w.sum(1)).reshape(dirs.shape[:-1])
def scarf(G, c):
    """Linen folded over the crown and knotted at the nape."""
    F = G.B.F; o = np.array([0, F.eye[1] + .022, -.006]); A = np.linspace(0, TAU, 37); edge = np.radians(np.interp(np.abs((A + math.pi) % TAU - math.pi), [0, .5, 1.1, 1.7, 2.4, math.pi], [56, 58, 74, 101, 118, 122])); v = np.linspace(.02, 1, 12); E = v[:, None] * edge[None]; D = np.stack([np.sin(E) * np.sin(A), np.cos(E), np.sin(E) * np.cos(A)], -1); f = np.sin(A[None] * 9 + E * 4) * .55 + np.sin(A[None] * 5 - E * 6) * .45; r = skull_radius(G, D, o) + .013 + .0035 * f * np.sin(v[:, None] * 2.6) + .012 * np.clip(-D[..., 2], 0, 1) * np.clip(D[..., 1] + .4, 0, 1); P = o + D * r[..., None]; inner = o + D[-1:] * (r[-1:] - .012)[..., None]
    W = lambda p: G.B.one(len(p), 'Head'); z = c['scarf']; G.sheet(np.concatenate([P, inner]), z, W, o, closed=True, shade=np.concatenate([np.clip(.92 + .14 * f, 0, 1), np.full((1, 37), .4)])); knot = o + np.array([0, -.048, -.105]); G.solid(lathe([(.001, .017), (.016, .012), (.020, 0), (.015, -.013), (.001, -.017)], 'x', 9, at=knot), z, 'Head')
    for k in (-1, 1): t = np.linspace(0, 1, 6); q = np.stack([np.stack([knot[0] + k * (.010 + .030 * t) + w * (.35 + t * .9), knot[1] - .115 * t, knot[2] - .014 * np.sin(t * 3) - .006], -1) for w in (-.016, 0, .016)], 1); G.sheet(q, z, W, o, loose=np.repeat(t * .4, 3))
def hat(G, c):
    F = G.B.F; o = np.array([0, F.eye[1] + .066, -.012]); A = np.linspace(0, TAU, 33); wide = .185 * c.get('brim', 1.); prof = [(.001, .078), (.045, .076), (.074, .062), (.088, .028), (.094, 0), (.128, -.006), (wide * .85, -.014), (wide, -.022), (wide * .985, -.027), (.090, -.008)]; tilt = -.10
    P = np.array([[[math.sin(a) * r * .95, y + (.012 * math.sin(a * 2 + 1) + .008 * math.sin(a * 3)) * max(r - .094, 0) / .1, math.cos(a) * r * 1.10] for a in A] for r, y in prof]); c0, s0 = math.cos(tilt), math.sin(tilt); P = np.stack([P[..., 0], P[..., 1] * c0 - P[..., 2] * s0, P[..., 1] * s0 + P[..., 2] * c0], -1) + o; k0 = len(G.parts); G.sheet(P, STRAW, lambda p: G.B.one(len(p), 'Head'), o - [0, .10, 0], closed=True, shade=np.repeat([1, 1, 1, .95, .75, .9, 1, 1, .55, .35], 33)); G.parts[k0]['uv'] = np.stack([np.tile(A / TAU, 10) * 40, np.repeat(np.cumsum([0, .045, .03, .036, .03, .034, .03, .03, .006, .09]), 33) * 90], -1); G.parts[k0]['nrm'][8 * 33:] = [0, -1, .001]
    ring = np.array([[math.sin(a) * .0945 * .95, .010, math.cos(a) * .0945 * 1.10] for a in A[:-1]]); ring = np.stack([ring[:, 0], ring[:, 1] * c0 - ring[:, 2] * s0, ring[:, 1] * s0 + ring[:, 2] * c0], -1) + o; G.solid(sweep(ring, .007, 'x', 5, True, squash=1.), CLOTH_B, 'Head')

# ------------------------------------------------------------------- tools
def stool(add, floor, z):
    add(lathe([(.001, .43), (.155, .43), (.165, .415), (.160, .385), (.001, .385)], 'x', 16, at=(0, floor, z)), WOOD)
    for k in range(3): a = TAU * k / 3 + .5; add(sweep([(math.sin(a) * .10, floor + .39, z + math.cos(a) * .10), (math.sin(a) * .155, floor, z + math.cos(a) * .155)], .017, 'x', 6), WOOD)
def props(G, kind):
    """Modelled in the frame of the hands: see `prop` in villagers.gd."""
    S = Shape; add = lambda shape, zone, **kw: G.solid(shape, zone, PROP, **kw); rng = np.random.default_rng(4)
    if kind == 'broom':
        add(sweep([(0, y, 0) for y in np.linspace(.52, -.74, 6)], .0125, 'x', 7), WOOD); s = S()
        for k in range(26): a = rng.uniform(0, TAU); r = .020 * rng.random()**.5; o = np.array([math.cos(a) * r, 0, math.sin(a) * r]); s.merge(sweep([o + [0, -.70, 0], o * 1.8 + [0, -.82, 0], o * 3.6 + [rng.normal() * .01, -.98 - rng.random() * .05, 0]], [.006, .006, .003], 'x', 4))
        add(s, STRAW, hue=.4); add(lathe([(.030, .02), (.034, 0), (.030, -.02)], 'x', 9, at=(0, -.75, 0), caps=False), LEATHER)
    elif kind == 'staff': add(sweep([(.004 * math.sin(y * 5), y, .004 * math.cos(y * 4)) for y in np.linspace(.62, -.98, 12)], np.linspace(.013, .018, 12), 'x', 8), WOOD); add(lathe([(.001, .66), (.018, .65), (.024, .63), (.016, .60)], 'x', 9), WOOD)
    elif kind == 'lantern':
        add(sweep([(0, -.005 - .055 * math.sin(t), .045 * math.cos(t)) for t in np.linspace(0, math.pi, 9)][::-1], .0035, 'x', 5), METAL); add(lathe([(.001, -.052), (.012, -.056), (.052, -.082), (.055, -.090)], 'x', 6), METAL); add(lathe([(.056, -.232), (.058, -.246), (.001, -.250)], 'x', 6), METAL); add(lathe([(.030, -.094), (.040, -.15), (.036, -.225)], 'x', 8, caps=True), GLOW)
        for k in range(6): a = TAU * k / 6; add(sweep([(math.cos(a) * .050, -.088, math.sin(a) * .050), (math.cos(a) * .052, -.234, math.sin(a) * .052)], .0035, 'x', 4), METAL)
    elif kind == 'crate':
        s = S()
        for y in (-.085, -.005, .075):
            for z in (-.135, .135): s.merge(grid_box((.44, .062, .016), 'x', 9, .004, at=(0, y, z), segs=1))
            for x in (-.215, .215): s.merge(grid_box((.016, .062, .26), 'x', 9, .004, at=(x, y, 0), segs=1))
        for x in (-.2, .2):
            for z in (-.12, .12): s.merge(grid_box((.03, .23, .03), 'x', 9, .004, at=(x, -.005, z), segs=1))
        s.merge(grid_box((.42, .012, .26), 'x', 9, .003, at=(0, -.11, 0), segs=1)); add(s, WOOD); s = S()
        for k in range(17): s.merge(lathe([(.001, .034), (.022, .028), (.036, .002), (.024, -.026), (.001, -.034)], 'x', 7, at=(rng.uniform(-.165, .165), .070 + rng.random() * .035, rng.uniform(-.09, .09))))
        add(s, CLOTH_B, hue=.6)
    elif kind == 'basket':
        add(lathe([(.001, -.10), (.10, -.10), (.125, -.06), (.145, .03), (.150, .045), (.142, .045), (.115, -.05), (.001, -.06)], 'x', 18, caps=False), STRAW); add(sweep([(math.cos(t) * .145, .04 + math.sin(t) * .19, 0) for t in np.linspace(0, math.pi, 13)], .008, 'x', 6), STRAW); s = S()
        for k in range(9): s.merge(lathe([(.001, .042), (.030, .032), (.044, 0), (.028, -.034), (.001, -.040)], 'x', 8, at=(rng.uniform(-.08, .08), .02 + rng.random() * .02, rng.uniform(-.08, .08))))
        add(s, CLOTH_B, hue=.7)
    elif kind == 'amphora':
        add(lathe([(.001, -.23), (.040, -.23), (.050, -.21), (.105, -.08), (.130, .04), (.115, .13), (.050, .20), (.042, .27), (.060, .30), (.052, .30), (.034, .26)], 'x', 18, caps=False), CLAY)
        for sd in (-1, 1): add(sweep([(sd * .045, .25, 0), (sd * .105, .245, 0), (sd * .120, .19, 0), (sd * .108, .13, 0)], .010, 'x', 6), CLAY)
    elif kind == 'net':
        # Heaped over the knees and down to the ground in front of the bench.
        u, v = np.meshgrid(np.linspace(-1, 1, 23), np.linspace(0, 1, 21)); x = u * (.26 + .20 * v**1.5); y = np.interp(v, [0, .12, .45, .62, .9, 1], [.10, .075, .055, -.08, -.50, -.535]) + .018 * np.sin(u * 9 + v * 6) + .02 * np.cos(u * 4 - v * 9); z = np.interp(v, [0, .45, .62, .9, 1], [-.12, .24, .33, .40, .62]) + .025 * np.sin(u * 7 + v * 3); P = np.stack([x, y, z], -1); G.sheet(P, NET, lambda p: G.B.one(len(p), PROP), P - [0, 1, .4], tile=1.)
        for k in range(7): add(lathe([(.001, .022), (.020, .016), (.024, 0), (.018, -.018), (.001, -.022)], 'x', 8, at=(-.40 + k * .13, -.515 + .01 * (k % 2), .60 + .03 * math.sin(k * 2.))), STRAW)
        stool(add, -.56, -.13)
    elif kind == 'stool': stool(add, 0, -.02)
    elif kind == 'rope':
        add(sweep([(0, 0, -.10), (0, .004, .1), (0, -.01, .6), (0, -.10, 1.3), (0, -.32, 2.1), (0, -.72, 2.9), (0, -1.55, 3.7)], .011, 'x', 6), STRAW); add(sweep([(0, 0, -.10), (.03, -.18, -.20), (.09, -.55, -.24), (.18, -.93, -.10), (.34, -.95, .10), (.22, -.95, .30), (.05, -.94, .14), (.20, -.93, -.05)], .011, 'x', 6), STRAW)
    elif kind == 'bundle':
        s = S(); s.merge(grid_box((.34, .22, .24), 'x', .09, .09, .016, 3, segs=3)); add(s, CLOTH_B, smooth=70); add(lathe([(.03, .10), (.018, .13), (.05, .17), (.02, .165)], 'x', 9, caps=False), CLOTH_B)
        for r in (0, math.pi / 2): add(sweep([(math.cos(r) * .178 * math.sin(t) , .118 * math.cos(t), math.sin(r) * .128 * math.sin(t)) for t in np.linspace(0, TAU, 21)[:-1]], .008, 'x', 5, True), STRAW)
    elif kind == 'cloth':
        u, v = np.meshgrid(np.linspace(-1, 1, 13), np.linspace(0, 1, 9)); P = np.stack([u * .20, .03 - v * .30 - .015 * np.cos(u * 3), .015 * np.sin(u * 9 + v * 4) * v + .01], -1); G.sheet(P, CLOTH_B, lambda p: G.B.one(len(p), PROP), P - [0, 0, 1], loose=np.repeat(np.linspace(0, .7, 9), 13))

# ------------------------------------------------------------------ export
def forge(name):
    c = CAST[name]; B = Body(c['body']); seed = sorted(CAST).index(name) + 11; sets = []; grown = c.get('head', 1.)
    G = Figure(B); head(G, c, .27); tunic(G, c, seed); sleeves(G, c, seed); mittens(G) if c.get('mittens') else palms(G); legs(G, c)
    if c.get('apron'): apron(G, c)
    if c.get('wrap') is not None: wrap(G, c)
    if c.get('shawl') is not None: shawl(G, c)
    hair(G, c); brows(G, c); beard(G, c)
    if c.get('scarf') is not None: scarf(G, c)
    if c.get('hat'): hat(G, c)
    if c.get('beads'): beads(G)
    if c.get('locks'): locks(G, c)
    for p in c.get('props', []): props(G, p)
    full = join(G.parts)
    if grown != 1.:   # children carry bigger heads on the same frame
        k = full['W'][:, B.names.index('Head')] + full['W'][:, B.names.index('neck_01')] * .4; o = B.b['Head'] - [0, .01, 0]; full['pos'] = full['pos'] + (full['pos'] - o) * (k * (grown - 1))[:, None]
    lods = [full]
    for ratio in (.26, .07):
        x = np.c_[full['zone'] / 16., full['shade'], full['hue'], full['loose']]; W = full['W']; P, U, X, I, D = thin(full['pos'], full['uv'], W, full['idx'], None, ratio, x); lods.append(dict(pos=P, nrm=normals(P, I), uv=U, idx=I, W=X, zone=np.round(D[:, 0] * 16), shade=D[:, 1], hue=D[:, 2], loose=D[:, 3]))
    out = {'name': name, 'body': c['body'], 'bones': B.names, 'lods': []}; blob = b''
    for m in lods:
        top = np.argsort(-m['W'], 1)[:, :4]; w = np.take_along_axis(m['W'], top, 1); w /= np.maximum(w.sum(1, keepdims=True), 1e-9); q = np.round(w * 255).astype(int); q[:, 0] += 255 - q.sum(1); col = np.clip(np.c_[m['zone'] * 16 + 8, m['shade'] * 255, m['hue'] * 255, m['loose'] * 255], 0, 255); meta = {'count': len(m['pos']), 'triangles': len(m['idx'])}
        for k, v, t in (('pos', m['pos'], '<f4'), ('nrm', m['nrm'], '<f4'), ('uv', m['uv'], '<f4'), ('col', col, 'u1'), ('bones', top, 'u1'), ('weights', q, 'u1'), ('idx', m['idx'], '<i4')): d = np.ascontiguousarray(v, dtype=t).tobytes(); meta[k] = [len(blob), len(d)]; blob += d
        out['lods'].append(meta)
    folder = meshio.ROOT / '.build/forge/villagers'; folder.mkdir(parents=True, exist_ok=True); (folder / f'{name}.json').write_text(json.dumps(out)); (folder / f'{name}.bin').write_bytes(blob); print('FORGED', name, [l['triangles'] for l in out['lods']], 'triangles', len(blob) // 1024, 'KB', flush=True)

def join(parts):
    out = {}; n = 0; idx = []
    for p in parts: idx.append(p['idx'] + n); n += len(p['pos'])
    for k in ('pos', 'nrm', 'uv', 'zone', 'W', 'shade', 'hue', 'loose'): out[k] = np.concatenate([p[k] for p in parts])
    out['idx'] = np.concatenate(idx); return out

if '--' in sys.argv:
    start()
    for name in sys.argv[sys.argv.index('--') + 1:]:
        if name == 'list': print('NAMES', *CAST)
        else: forge(name)
