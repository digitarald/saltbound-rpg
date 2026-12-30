"""Forges the people: smooth heads and hands, corneas, brows, lashes, grooms.
Blender side:  blender -b --factory-startup -P tools/forge/people.py -- head 0|1
Input is the licensed sculpt unpacked by dump_people.gd. Godot axes throughout."""
import sys, json, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bl import *
import meshio
from face import *
SIZE = 2048

def subdivide(parts, bone_y):
    """Weld, recover quads, Catmull-Clark; UVs and bindings are carried along."""
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('uv'); old = bm.loops.layers.uv.new('old'); dl = bm.verts.layers.deform.verify()
    names = parts[0]['binds']; offset = 0; mat = 0
    for part in parts:
        used = np.unique(part['idx']); at = {}
        for i in used:
            v = bm.verts.new(part['pos'][i]); at[int(i)] = v
            for b, w in zip(part['bones'][i], part['weights'][i]):
                if w > 0: k = names.index(part['binds'][b]); v[dl][k] = v[dl].get(k, 0) + float(w)
        for t in part['idx']:
            if part['name'] == 'FaceAndNeck' and np.abs(part['pos'][t][:, 0]).max() > .088 and part['pos'][t][:, 1].max() < bone_y: continue   # always under the tunic
            try: f = bm.faces.new([at[int(t[0])], at[int(t[2])], at[int(t[1])]])
            except ValueError: continue
            f.material_index = mat; f.smooth = True
            for l, i in zip(f.loops, (t[0], t[2], t[1])): l[uvl].uv = part['uv'][i]; l[old].uv = part['uv'][i]
        mat += 1
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-5)
    bmesh.ops.join_triangles(bm, faces=bm.faces[:], cmp_uvs=True, angle_face_threshold=.7, angle_shape_threshold=.9)
    me = bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free()
    for i in range(mat): me.materials.append(bpy.data.materials.new(str(i)))
    ob = bpy.data.objects.new('m', me); bpy.context.scene.collection.objects.link(ob)
    for n in names: ob.vertex_groups.new(name=n)
    return ob

def evaluate(ob, levels, names):
    m = ob.modifiers.get('s') or ob.modifiers.new('s', 'SUBSURF'); m.levels = levels; m.uv_smooth = 'PRESERVE_BOUNDARIES'
    dg = bpy.context.evaluated_depsgraph_get(); dg.update(); me = ob.evaluated_get(dg).to_mesh(); me.calc_loop_triangles()
    n = len(me.vertices); P = np.empty(n * 3); me.vertices.foreach_get('co', P); P = P.reshape(-1, 3); N = np.empty(n * 3); me.vertices.foreach_get('normal', N); N = N.reshape(-1, 3)
    T = np.empty(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get('loops', T); L = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', L)
    M = np.empty(len(me.loop_triangles), int); me.loop_triangles.foreach_get('material_index', M)
    uv = []
    for k in ('uv', 'old'): a = np.empty(len(me.loops) * 2); me.uv_layers[k].data.foreach_get('uv', a); uv.append(a.reshape(-1, 2))
    W = np.zeros((n, len(names)))
    for v in me.vertices:
        for g in v.groups: W[v.index, g.group] = g.weight
    top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    # split only where UVs differ
    key = np.c_[L, np.round(uv[0] * 65536), np.round(uv[1] * 65536)].astype(np.int64); u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    at = L[first]; tri = inv[T.reshape(-1, 3)]
    return dict(pos=P[at], nrm=unit(N[at]), uv=uv[0][first], old=uv[1][first], bones=top[at], weights=w[at], idx=tri, part=M, vert=at)

def atlas(ob):
    """Give the face most of the page: scale islands by importance and shelf-pack."""
    me = ob.data; bm = bmesh.new(); bm.from_mesh(me); uvl = bm.loops.layers.uv['uv']; bm.faces.ensure_lookup_table(); seen = set(); islands = []
    for f0 in bm.faces:
        if f0.index in seen: continue
        st, isl = [f0], []; seen.add(f0.index)
        while st:
            f = st.pop(); isl.append(f)
            for l in f.loops:
                o = l.link_loop_radial_next
                if o is l or o.face.index in seen or o.face.material_index != f.material_index: continue
                if (l[uvl].uv - o.link_loop_next[uvl].uv).length < 1e-4 and (l.link_loop_next[uvl].uv - o[uvl].uv).length < 1e-4: seen.add(o.face.index); st.append(o.face)
        islands.append(isl)
    boxes = []
    for isl in islands:
        q = np.array([l[uvl].uv[:] for f in isl for l in f.loops]); area = sum(f.calc_area() for f in isl); lo, hi = q.min(0), q.max(0)
        flat = sum(abs(0.5 * sum(a[uvl].uv.x * b[uvl].uv.y - b[uvl].uv.x * a[uvl].uv.y for a, b in zip(f.loops, list(f.loops)[1:] + [f.loops[0]]))) for f in isl)
        c = np.mean([f.calc_center_median()[:] for f in isl], 0); density = math.sqrt(flat / max(area, 1e-9))
        boxes.append([isl, lo, hi, density, c])
    face = max(boxes, key=lambda b: len(b[0]) if b[4][2] > .02 else 0); goal = .60 / (face[2] - face[1])[0] * face[3]
    pad = 7 / SIZE; placed = []; order = sorted(boxes, key=lambda b: (b is not face, -(b[2] - b[1])[1]))
    def pack(minor):
        free = [(pad, pad, 1 - 2 * pad, 1 - 2 * pad)]; spots = []   # guillotine packing
        for b in order: b[5:] = [(1. if b is face else minor * (1. if b[4][1] > 1.55 and len(b[0]) > 60 else .7)) * goal / b[3]]
        for b in sorted(order, key=lambda b: (b is not face, -max((b[2] - b[1]) * b[5]))):
            w, h = (b[2] - b[1]) * b[5] + pad; fit = sorted((r for r in free if r[2] >= w and r[3] >= h), key=lambda r: min(r[2] - w, r[3] - h))
            if not fit: return None
            x, y, rw, rh = fit[0]; free.remove(fit[0]); spots.append((b, x, y))
            if rw - w > rh - h: free += [(x + w, y, rw - w, rh), (x, y + h, w, rh - h)]
            else: free += [(x + w, y, rw - w, h), (x, y + h, rw, rh - h)]
        return spots
    minor = .9
    while (spots := pack(minor)) is None: minor *= .94
    for b, x, y in spots:
        for f in b[0]:
            for l in f.loops: q = (np.array(l[uvl].uv[:]) - b[1]) * b[5]; l[uvl].uv = (x + q[0], y + q[1])
    bm.to_mesh(me); bm.free(); print('ATLAS', len(islands), 'islands, minor scale %.2f' % minor)

def rims(tree, F):
    """Upper and lower lid edges of the +x eye, found by looking at it."""
    up, low = [], []
    for x in np.linspace(-.92, .92, 41) * F.er:
        for sign, out in ((1, up), (-1, low)):
            last = None
            for k in np.arange(0, 1.15, .02) * F.er:
                y = sign * k; hit = tree.ray_cast(Vector((F.eye[0] + x, F.eye[1] + y, F.eye[2] + .06)), Vector((0, 0, -1)))
                if hit[0] is not None and hit[0].z > F.eye[2] + math.sqrt(max(F.er**2 - x * x - y * y, 0)) * .82 - .0004: last = np.array(hit[0][:]); break
            if last is not None: out.append(last)
    return np.array(up), np.array(low)

def tuck(face, tunic, bones):
    """Keep the neck inside its collar; the two were authored for different builds."""
    tree = BVHTree.FromPolygons([tuple(map(float, q)) for q in tunic['pos']], [tuple(map(int, t)) for t in tunic['idx']]); pos = face['pos'].astype(float).copy(); a, b = np.array(bones['spine_03']), np.array(bones['Head']); moved = 0
    rim = tunic['pos'][:, 1].max() + .012
    for i in np.unique(face['idx']):
        p = pos[i]
        if p[1] > rim or (p[2] > .045 and p[1] > bones['Head'][1] - .045): continue   # never the jaw
        c = a + (b - a) * (p[1] - a[1]) / (b[1] - a[1]); c[1] = p[1]; d = p - c; r = np.linalg.norm(d)
        if r < 1e-4: continue
        d /= r; reach = [h[3] for y in ((0, -.012, -.024, -.036) if d[2] < 0 else (0, -.012, -.024)) for h in [tree.ray_cast(Vector(c + [0, y, 0]), Vector(d))] if h[0] is not None]
        if reach and r > min(reach) - .006: pos[i] = c + d * max(min(reach) - .006, .02); moved += 1
    print('TUCKED', moved); return pos

def head(body):
    bones, parts = load(body); F = Face(body, parts); face = parts['FaceAndNeck']; hands = next(v for k, v in parts.items() if k.endswith('Arms_1'))
    face['pos'] = tuck(face, next(v for k, v in parts.items() if k.endswith('_Ranger_Body')), bones)
    ob = subdivide([face, hands], bones['Head'][1] - .035); atlas(ob); names = face['binds']; mesh = evaluate(ob, 1, names); fine = evaluate(ob, 2, names)
    tree = BVHTree.FromPolygons([tuple(q) for q in fine['pos']], [tuple(map(int, t)) for t in fine['idx'][fine['part'] == 0]])
    up, low = rims(tree, F); print('LIDS', len(up), len(low), up[len(up) // 2].round(4), low[len(low) // 2].round(4))
    # ---- blink: how far each lid vertex travels down and forward to close
    d = mirror(mesh['pos']) - F.eye; r = np.linalg.norm(d, axis=1); on = (mesh['part'] >= 0).all(); blink = np.zeros((len(d), 2))
    uc = up[:, 1].max() - F.eye[1]; lc = low[:, 1].min() - F.eye[1]; opened = np.interp(d[:, 0], up[:, 0] - F.eye[0], up[:, 1] - F.eye[1]) - np.interp(d[:, 0], low[:, 0] - F.eye[0], low[:, 1] - F.eye[1])
    upper = np.interp(d[:, 0], up[:, 0] - F.eye[0], up[:, 1] - F.eye[1]); above = d[:, 1] - upper; fall = smoothstep(.0095, .0005, above) * (above > -.0025) * smoothstep(1.35, .95, np.abs(d[:, 0]) / F.er) * (d[:, 2] > 0) * (r < .034)
    ny = d[:, 1] - fall * opened * .96; reach = F.er * 1.055; z_now = d[:, 2]; z_want = np.sqrt(np.clip(reach**2 - np.clip(d[:, 0], -reach, reach)**2 - ny**2, 0, None)); blink[:, 0] = fall * opened * .96; blink[:, 1] = fall * np.maximum(z_want - z_now, 0)
    surf = dict(mat='skin', pos=mesh['pos'], nrm=mesh['nrm'], uv=mesh['uv'], uv2=blink, bones=mesh['bones'], weights=mesh['weights'], idx=mesh['idx'][:, [0, 2, 1]].ravel(), tangents=True)
    print('FORGED skin', body, meshio.write(f'skin_{body}', [surf], 'people'), 'triangles')
    eyes(F, names); brows(F, parts, names, tree, up, low, opened)
    np.savez(PEOPLE / f'form_{body}.npz', up=up, low=low, **{k: fine[k] for k in ('pos', 'nrm', 'uv', 'old', 'idx', 'part')})

def rigid(n, names, bone='Head'):
    b = np.zeros((n, 4), int); b[:, 0] = names.index(bone); w = np.zeros((n, 4)); w[:, 0] = 1; return b, w

def eyes(F, names):
    """Globe with a real corneal bulge; UV carries the gaze-plane position in radii."""
    rings, seg = 18, 28; pos, nrm, uv, idx = [], [], [], []
    for side in (1, -1):
        base = sum(len(q) for q in pos); th = np.linspace(0, 1, rings + 1)**1.15 * math.radians(104); ph = np.arange(seg) * 2 * math.pi / seg; T, H = np.meshgrid(th, ph, indexing='ij')
        d = np.stack([np.sin(T) * np.cos(H), np.sin(T) * np.sin(H), np.cos(T)], -1).reshape(-1, 3); s = np.sin(T).ravel(); bulge = .055 * smoothstep(.47, .10, s) * (T.ravel() < 1.5)
        q = d * (F.er * (1 + bulge))[:, None]; pos.append(q + F.eye * [side, 1, 1]); g = d.copy(); g[:, :2] *= (1 + .55 * smoothstep(.02, .30, s) * smoothstep(.52, .38, s) * (T.ravel() < 1.5))[:, None]; nrm.append(unit(g))
        uv.append(d[:, :2] * .5 + .5)
        i, j = np.meshgrid(np.arange(rings), np.arange(seg), indexing='ij'); a, b = i * seg + j, i * seg + (j + 1) % seg; c, e = a + seg, b + seg
        idx.append(np.stack([a, b, c, b, e, c], -1).reshape(-1, 3) + base)
    pos = np.concatenate(pos); bn, w = rigid(len(pos), names)
    meshio.write(f'eyes_{F.body}', [dict(mat='eye', pos=pos, nrm=np.concatenate(nrm), uv=np.concatenate(uv), bones=bn, weights=w, idx=np.concatenate(idx).ravel(), tangents=True)], 'people')

class Cards:
    """Ribbon builder shared by brows, lashes and grooms."""
    def __init__(s): s.pos, s.nrm, s.uv, s.uv2, s.col, s.tan, s.idx, s.n = [], [], [], [], [], [], [], 0
    def add(s, line, side, normal, width, strip, shade, rand, v=(0., 1.), kind=0., blink=None, taper=.35, flip=False):
        line = np.asarray(line, float); K = len(line); t = np.linspace(0, 1, K); w = np.broadcast_to(width, K) * (1 - taper * t**2); side = unit(np.broadcast_to(side, (K, 3))); normal = unit(np.broadcast_to(normal, (K, 3)))
        a, b = line - side * w[:, None] / 2, line + side * w[:, None] / 2; u0, u1 = (strip + .02) / 8, (strip + .98) / 8
        if flip: u0, u1 = u1, u0
        s.pos += [np.stack([a, b], 1).reshape(-1, 3)]; bend = .38; s.nrm += [np.stack([unit(normal - side * bend), unit(normal + side * bend)], 1).reshape(-1, 3)]
        vv = v[0] + (v[1] - v[0]) * t; s.uv += [np.stack([np.c_[np.full(K, u0), vv], np.c_[np.full(K, u1), vv]], 1).reshape(-1, 2)]; s.uv2 += [np.repeat(np.zeros((K, 2)) if blink is None else np.broadcast_to(blink, (K, 2)), 2, 0)]
        s.col += [np.repeat(np.c_[np.broadcast_to(shade, K), np.full(K, rand), np.full(K, kind), t], 2, 0)]; along = unit(np.gradient(line, axis=0)); s.tan += [np.repeat(np.c_[along, np.ones(K)], 2, 0)]
        k = np.arange(K - 1) * 2 + s.n; s.idx += [np.stack([k, k + 1, k + 2, k + 1, k + 3, k + 2], 1).reshape(-1, 3)]; s.n += 2 * K
    def surface(s, names, weights=None):
        pos = np.concatenate(s.pos); b, w = rigid(s.n, names) if weights is None else weights(pos)
        return dict(mat='hair', pos=pos, nrm=np.concatenate(s.nrm), uv=np.concatenate(s.uv), uv2=np.concatenate(s.uv2), col=np.concatenate(s.col), tan=np.concatenate(s.tan), bones=b, weights=w, idx=np.concatenate(s.idx).ravel())

def brows(F, parts, names, tree, up, low, opened):
    rng = np.random.default_rng(31 + F.body); C = Cards(); b = parts['Eyebrows']['pos']; b = b[np.unique(parts['Eyebrows']['idx'])]; b = b[b[:, 0] > 0]
    # the authored brow includes a lash strip on the slender body: keep what sits above the lid
    b = b[b[:, 1] > F.eye[1] + .009] if (b[:, 1] > F.eye[1] + .009).sum() > 60 else b
    xs = np.linspace(b[:, 0].min(), b[:, 0].max(), 14); mid = np.array([[x, np.median(b[np.abs(b[:, 0] - x) < .004][:, 1])] for x in xs]); mid[:, 1] = np.convolve(np.pad(mid[:, 1], 2, 'edge'), np.ones(5) / 5, 'valid')
    thick = .0052 if F.body == 0 else .0040
    for side in (1, -1):
        for i in range(330 if F.body == 0 else 270):
            t = rng.random()**.9; x = xs[0] + .002 + (xs[-1] - xs[0] - .003) * t; band = thick * (.62 + .6 * math.sin(min(t * 1.5, 1) * math.pi * .62)) * (1 - .72 * max(t - .5, 0) / .5); o = rng.uniform(-1, 1) * band * .62
            y = np.interp(x, mid[:, 0], mid[:, 1]) + o - .0012 + np.interp(t, [0, .5, 1], [-.0026, 0, .0012]); hit = tree.ray_cast(Vector((x * side, y, F.eye[2] + .09)), Vector((0, 0, -1)))
            if hit[0] is None: continue
            nor = np.array(hit[1][:]); nor *= np.sign(nor[2]) or 1; tilt = np.interp(t, [0, .15, .45, 1], [1.35, .85, .30, -.32]) - o / band * .35 + rng.normal() * .12; run = np.array([math.cos(tilt) * side, math.sin(tilt), 0]); run = unit(run - nor * run.dot(nor)); L = rng.uniform(.0062, .0092) * (1 - .3 * t)
            root = np.array(hit[0][:]) + nor * .0001; line = [root + run * L * s + nor * (.0011 * math.sin(s * 2.2)) for s in (0, .5, 1)]; C.add(line, np.cross(nor, run), nor, .0019, 6, .72 + .2 * rng.random(), rng.random(), kind=.5, taper=.5, flip=rng.random() < .5)
    lid_open = np.interp(up[:, 0], low[:, 0], up[:, 1] * 0 + 1) * (up[:, 1] - np.interp(up[:, 0], low[:, 0], low[:, 1]))
    for side in (1, -1):
        for edge, count, L0, rise in ((up, 64 if F.body else 52, .0088 if F.body else .0070, .75), (low, 18, .0032, -.45)):
            s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))]; s /= s[-1]
            for i in range(count):
                t = np.clip((i + .5) / count + rng.normal() * .006, .02, .98); p = np.array([np.interp(t, s, edge[:, k]) for k in range(3)]); fan = (p[0] - F.eye[0]) / F.er; L = L0 * (.62 + .55 * t) * rng.uniform(.85, 1.1)
                out = unit(np.array([fan * .55 + .12, .05 if rise > 0 else -.25, 1.])); line = [p + out * L * k * .9 + np.array([0, rise * L * k**2.1, 0]) for k in (0, .4, .75, 1)]; line = np.array(line) * [side, 1, 1]
                travel = np.interp(p[0], up[:, 0], lid_open) * .96 if rise > 0 else 0; C.add(line, np.array([side, 0, -.3 * fan]), np.array([0, .8 * np.sign(rise), .6]), .0022, 6, .5, .3, kind=1., taper=.55, blink=(travel, .0012 if rise > 0 else 0), flip=rng.random() < .5)
    print('FORGED brows', F.body, meshio.write(f'brows_{F.body}', [C.surface(names)], 'people'), 'triangles')

if __name__ == '__main__' and '--' in sys.argv:
    args = sys.argv[sys.argv.index('--') + 1:]
    if args[0] == 'head': head(int(args[1]))
    else:
        import grooms; grooms.forge(int(args[1]), args[2:])
