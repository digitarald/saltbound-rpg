"""Blender-side modelling kit: numpy-first shapes, bakes and neutral export.
Author in Godot axes (Y up); conversion happens only when Blender needs it."""
import bpy, bmesh, math, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import meshio

def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
_g = {}
def gnoise(p, scale, seed=0, octaves=4, gain=.5, ridged=False):
    """3-D gradient noise on arbitrary points."""
    p = np.asarray(p, float) / scale; out = np.zeros(len(p)); amp, norm = 1., 0.
    for o in range(octaves):
        if seed + o not in _g: _g[seed + o] = unit(np.random.default_rng(abs(seed * 77 + o)).normal(size=(4096, 3)))
        G = _g[seed + o]; i = np.floor(p).astype(np.int64); f = p - i; s = f**3 * (f * (f * 6 - 15) + 10); n = np.zeros(len(p))
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    h = ((i[:, 0] + dx) * 73856093 ^ (i[:, 1] + dy) * 19349663 ^ (i[:, 2] + dz) * 83492791) & 4095
                    w = (s[:, 0] if dx else 1 - s[:, 0]) * (s[:, 1] if dy else 1 - s[:, 1]) * (s[:, 2] if dz else 1 - s[:, 2])
                    n += w * (G[h] * (f - [dx, dy, dz])).sum(-1)
        n *= 1.5
        if ridged: n = 1 - 2 * np.abs(n)
        out += n * amp; norm += amp; amp *= gain; p = p * 2.03 + 11.7
    return out / norm

class Shape:
    """Polygon soup with per-face material names and UVs."""
    def __init__(s): s.v, s.f, s.m, s.uv = [], [], [], []
    def add(s, verts, faces, mat, uvs=None):
        k = len(s.v); s.v += [tuple(map(float, q)) for q in verts]
        for j, f in enumerate(faces): s.f.append([i + k for i in f]); s.m.append(mat); s.uv.append(uvs[j] if uvs else None)
        return s
    def merge(s, o, at=(0, 0, 0), yaw=0., scale=1., pitch=0., roll=0.):
        cy, sy, cp, sp, cr, sr = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll)
        R = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
        k = len(s.v); s.v += [tuple(q) for q in (np.array(o.v) * scale) @ R.T + at]
        s.f += [[i + k for i in f] for f in o.f]; s.m += o.m; s.uv += o.uv; return s

def grid_box(size, mat, cell=.45, bevel=.02, jitter=0., seed=0, at=(0, 0, 0), yaw=0., uv_axis=None, segs=2, pitch=0., roll=0.):
    """Subdivided, bevelled block. Vertices are dense enough to hold baked light."""
    sx, sy, sz = size; bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    if bevel > 0: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .45), segments=segs, profile=.6, affect='EDGES')
    for axis, L in enumerate(size):
        n = int(L / cell)
        for k in range(1, n):
            c = -L / 2 + L * k / n; no = [0, 0, 0]; no[axis] = 1; co = [0, 0, 0]; co[axis] = c
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    v = np.array([q.co[:] for q in bm.verts])
    if jitter: v = v + unit(v) * (gnoise(v + seed * 3.1, .35, seed, 3) * jitter)[:, None]
    bm.verts.index_update(); s = Shape(); long = int(np.argmax(size)) if uv_axis is None else uv_axis
    faces, uvs = [], []
    for f in bm.faces:
        faces.append([q.index for q in f.verts]); n = np.abs(np.array(f.normal[:])); cross = [a for a in range(3) if a != long]
        o = cross[1] if n[cross[0]] > n[cross[1]] else cross[0]
        uvs.append([(q.co[long] + seed * .37, q.co[o] + seed * .61) for q in f.verts])
    s.add(v, faces, mat, uvs); bm.free(); return Shape().merge(s, at, yaw, 1, pitch, roll)

def lathe(profile, mat, sides=32, at=(0, 0, 0), flute=0, depth=0., arc=1., caps=True, uvs=True):
    """Revolve (radius, y) pairs. Optional Doric fluting."""
    prof = np.array(profile, float); n = len(prof); s = Shape(); a = np.linspace(0, 2 * np.pi * arc, sides + 1)[:sides if arc == 1 else sides + 1]; m = len(a)
    f = 1 - depth * (np.abs(np.sin(a * flute / 2))**.75) if flute else np.ones(m)
    v = np.concatenate([np.stack([np.cos(a) * r * (f if r > .02 else 1), np.full(m, y), np.sin(a) * r * (f if r > .02 else 1)], -1) for r, y in prof]); faces, uv = [], []
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(prof, axis=0).T))])
    for i in range(n - 1):
        for j in range(m if arc == 1 else m - 1):
            k = (j + 1) % m; faces.append([i * m + j, (i + 1) * m + j, (i + 1) * m + k, i * m + k]); w = prof[:, 0].max() * 2 * np.pi / m
            uv.append([(L[i], j * w), (L[i + 1], j * w), (L[i + 1], (j + 1) * w), (L[i], (j + 1) * w)])
    if caps and arc == 1:
        if prof[0, 0] > .001: faces.append(list(range(m))); uv.append([(v[q][0], v[q][2]) for q in range(m)])
        if prof[-1, 0] > .001: faces.append(list(range((n - 1) * m, n * m))[::-1]); uv.append([(v[q][0], v[q][2]) for q in faces[-1]])
    return s.add(v + np.array(at), faces, mat, uv)

def sweep(path, radius, mat, sides=8, closed=False, squash=1.):
    p = np.array(path, float); n = len(p); t = unit(np.gradient(p, axis=0)) if not closed else unit(np.roll(p, -1, 0) - np.roll(p, 1, 0)); a = unit(np.cross(t[0], [.21, .93, .3])); rad = np.broadcast_to(radius, n); v = []
    for i in range(n):
        a = unit(a - t[i] * (a @ t[i])); b = np.cross(t[i], a); g = np.linspace(0, 2 * np.pi, sides, endpoint=False); v.append(p[i] + (np.cos(g)[:, None] * a + np.sin(g)[:, None] * b * squash) * rad[i])
    f, uv = [], []; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for i in range(n if closed else n - 1):
        q = (i + 1) % n
        for j in range(sides): k = (j + 1) % sides; f.append([i * sides + j, i * sides + k, q * sides + k, q * sides + j]); l2 = L[q] if q else L[-1]; w = .2 / sides; uv.append([(L[i], j * w), (L[i], (j + 1) * w), (l2, (j + 1) * w), (l2, j * w)])
    if not closed: f += [list(range(sides))[::-1], list(range((n - 1) * sides, n * sides))]; uv += [[(0, 0)] * sides] * 2
    return Shape().add(np.concatenate(v), f, mat, uv)

def cloth(w, h, mat, sag=.2, nx=14, ny=10, hang=None, seed=0):
    u, v = np.meshgrid(np.linspace(0, 1, nx + 1), np.linspace(0, 1, ny + 1)); p = np.stack([(u - .5) * w, -sag * np.sin(np.pi * u) * np.sin(np.pi * np.clip(v, .05, .95)) + .02 * np.sin(u * 19 + seed), (v - .5) * h], -1).reshape(-1, 3)
    if hang: p = hang(u.ravel(), v.ravel())
    f = [[j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i] for j in range(ny) for i in range(nx)]
    k = len(p); return Shape().add(np.concatenate([p, p - [0, .012, 0]]), f + [[a + k for a in q[::-1]] for q in f], mat)

def to_object(shape, name='o'):
    me = bpy.data.meshes.new(name); v = np.array(shape.v); me.from_pydata([(q[0], -q[2], q[1]) for q in v], [], shape.f); mats = sorted(set(shape.m))
    for m in mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    me.polygons.foreach_set('material_index', [mats.index(m) for m in shape.m]); layer = me.uv_layers.new(name='UV'); k = 0; data = []
    for f, uv in zip(shape.f, shape.uv):
        for j in range(len(f)): data += list(uv[j]) if uv else [0, 0]
    layer.data.foreach_set('uv', data); me.validate(); me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); return o

def decimate(o, ratio):
    c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c); m = c.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(c.evaluated_get(dg)); c.modifiers.clear(); c.data = me; return c

def export(o, name, folder='kit', ao_dist=1.2, rays=36, smooth=38, base=None, ground=True, ao_from=None, splash=True, material_noise=0.):
    """Bake occlusion + curvature into vertex colour, split by angle, write."""
    me = o.data; me.calc_loop_triangles(); nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); vn = np.empty(nv * 3); me.vertices.foreach_get('normal', vn); vn = vn.reshape(-1, 3)
    src = (ao_from or o).data; tree = BVHTree.FromPolygons([v.co[:] for v in src.vertices], [p.vertices[:] for p in src.polygons]); rng = np.random.default_rng(5); lo = co[:, 2].min() if base is None else base
    i = np.arange(rays) + .5; ph = np.arccos(1 - i / rays); th = np.pi * (1 + 5**.5) * i; hemi = np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], -1); ao = np.zeros(nv)
    for k in range(nv):
        n = vn[k]; t = unit(np.cross(n, [.3, .5, .81])); b = np.cross(n, t); d = hemi[:, :1] * t + hemi[:, 1:2] * b + hemi[:, 2:] * n; p = Vector(co[k] + n * .015); occ = 0.; tot = 0.
        for j in range(rays):
            w = hemi[j, 2]; tot += w; hit = tree.ray_cast(p, Vector(d[j]), ao_dist)
            if hit[0] is not None: occ += w * (1 - hit[3] / ao_dist)**.6
            elif ground and d[j][2] < -.02 and (p.z - lo) / -d[j][2] < ao_dist: occ += w * .8 * (1 - (p.z - lo) / -d[j][2] / ao_dist)
        ao[k] = 1 - occ / tot
    ed = np.empty(len(me.edges) * 2, int); me.edges.foreach_get('vertices', ed); ed = ed.reshape(-1, 2); acc = np.zeros((nv, 3)); cnt = np.zeros(nv); d = unit(co[ed[:, 1]] - co[ed[:, 0]]); np.add.at(acc, ed[:, 0], d); np.add.at(acc, ed[:, 1], -d); np.add.at(cnt, ed.ravel(), 1)
    curv = -(acc / np.maximum(cnt, 1)[:, None] * vn).sum(-1); edge = np.clip(.5 + curv * 1.1, 0, 1); hue = gnoise(co, .9, 3, 2) * .5 + .5
    nt = len(me.loop_triangles); tv = np.empty(nt * 3, int); me.loop_triangles.foreach_get('vertices', tv); tl = np.empty(nt * 3, int); me.loop_triangles.foreach_get('loops', tl); tm = np.empty(nt, int); me.loop_triangles.foreach_get('material_index', tm); fn = np.empty(nt * 3); me.loop_triangles.foreach_get('normal', fn); fn = fn.reshape(-1, 3)
    uv = np.zeros((len(me.loops), 2)); 
    if me.uv_layers: q = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get('uv', q); uv = q.reshape(-1, 2)
    # angle-weighted smoothing groups: average only faces within `smooth` degrees
    area = np.empty(nt); me.loop_triangles.foreach_get('area', area); cn = np.repeat(fn, 3, 0); inc = [[] for _ in range(nv)]
    for k, v in enumerate(tv): inc[v].append(k // 3)
    lim = math.cos(math.radians(smooth)); out = np.empty((nt * 3, 3))
    for k, v in enumerate(tv):
        fs = np.array(inc[v]); f0 = fn[k // 3]; good = fs[(fn[fs] @ f0) > lim]; out[k] = (fn[good] * area[good][:, None]).sum(0)
    out = unit(out); surfaces = []
    for mi, m in enumerate(me.materials):
        sel = np.nonzero(np.repeat(tm, 3) == mi)[0]
        if len(sel) == 0: continue
        key = np.concatenate([co[tv[sel]].round(4), out[sel].round(2), uv[tl[sel]].round(3)], 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); s = sel[first]; c = co[tv[s]]; n = out[s]
        height = np.clip((c[:, 2] - lo) / 4., 0, 1) if splash else np.ones(len(c)); col = np.stack([ao[tv[s]], edge[tv[s]], hue[tv[s]], height], -1); idx = inv.reshape(-1, 3)[:, ::-1].ravel()
        surfaces.append(dict(mat=m.name, pos=np.stack([c[:, 0], c[:, 2], -c[:, 1]], -1), nrm=np.stack([n[:, 0], n[:, 2], -n[:, 1]], -1), uv=uv[tl[s]], col=col, idx=idx))
    t = meshio.write(name, surfaces, folder); print('FORGED %s %d tris' % (name, t), flush=True); return t

def bake(shape, name, **kw):
    o = to_object(shape, name); t = export(o, name, **kw); bpy.data.objects.remove(o); return t

def start(): bpy.ops.wm.read_factory_settings(use_empty=True)
