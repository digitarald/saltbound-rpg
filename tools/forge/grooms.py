"""Grows four hairstyles from the scalp as strand cards. Roots are scattered over
the real hairline, combed along the skull, then released to fall and collide."""
from bl import *
from face import *
import meshio
from people import Cards

class Scalp:
    def __init__(s, body):
        _, parts = load(body); s.F = Face(body, parts); s.names = parts['FaceAndNeck']['binds']; f = np.load(PEOPLE / f'form_{body}.npz'); s.pos = f['pos'].astype(float); s.tri = f['idx'][f['part'] == 0]
        s.tree = BVHTree.FromPolygons([tuple(q) for q in s.pos], [tuple(map(int, t)) for t in s.tri]); a, b, c = (s.pos[s.tri[:, k]] for k in range(3)); s.area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2; s.body = body
    def near(s, p):
        q, n, _, d = s.tree.find_nearest(Vector(p)); q, n = np.array(q[:]), np.array(n[:]); out = p - s.F.skull
        if n.dot(q - s.F.skull * [0, 1, 1]) < 0 and n[1] > -.5: n = -n
        return q, n, (p - q).dot(n)
    def roots(s, count, where, gap, rng, soft=.55):
        """Blue-noise roots inside the hairline, denser first come first served."""
        t = rng.choice(len(s.area), count * 14, p=s.area / s.area.sum()); r = rng.random((len(t), 2)); r[r.sum(1) > 1] = 1 - r[r.sum(1) > 1]; T = s.tri[t]; p = s.pos[T[:, 0]] * (1 - r.sum(1))[:, None] + s.pos[T[:, 1]] * r[:, :1] + s.pos[T[:, 2]] * r[:, 1:]
        p = p[(scalp(p, s.F, .003) > soft) & where(p)]; taken, out = {}, []
        for q in p:
            k = tuple(np.floor(q / gap).astype(int))
            if any(np.sum((o - q)**2) < gap**2 for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for o in taken.get((k[0] + dx, k[1] + dy, k[2] + dz), ())): continue
            taken.setdefault(k, []).append(q); out.append(q)
            if len(out) == count: break
        return np.array(out)
    def grow(s, root, length, steps, want, lift, hold=1.):
        """want(p, n, t) steers; lift(t) is clearance; hold keeps strands on the skull."""
        p = root.copy(); line, normals = [p.copy()], [s.near(p)[1]]; h = length / steps
        for k in range(1, steps + 1):
            t = k / steps; q, n, d = s.near(p); g = np.asarray(want(p, n, t), float); on = hold(p, n, t) if callable(hold) else hold; g = unit(g - n * g.dot(n) * on); p = p + g * h; q, n, d = s.near(p); clear = lift(t)
            if on > .5: p = q + n * clear * on + (p - q) * (1 - on)
            elif d < clear: p = q + n * clear
            line.append(p.copy()); normals.append(n)
        return np.array(line), np.array(normals)
    def soft_normals(s, line, normals, amount=.55): return unit(normals * (1 - amount) + unit(line - s.F.skull) * amount)

def put(C, S, line, normals, width, strip, shade, rng, roll=.35, v=(0., 1.), taper=.35, even=False):
    along = unit(np.gradient(line, axis=0)); n = S.soft_normals(line, normals); side = unit(np.cross(n, along)); a = rng.normal() * roll; side = side * math.cos(a) + n * math.sin(a); C.add(line, side, n, width, strip, shade, .35 + .3 * rng.random() if even else rng.random(), v=v, taper=taper, flip=rng.random() < .5)
    if even: C.col[-1][:, 3] = .34 + .16 * C.col[-1][:, 3]   # short hair has no visible root or bleached tip

def undercut(C, S, rng, where, count, gap, length, sweep, width=.011, tilt=.35, steps=2, clear=.004, strips=(7, 7, 3)):
    """Short cards that turn a painted scalp into cropped hair."""
    for r in S.roots(count, where, gap, rng, .35):
        L = length(r) * rng.uniform(.8, 1.2); line, n = S.grow(r, L, steps, lambda p, n, t: sweep(p) + rng.normal(size=3) * .22 + n * tilt, lambda t: .0006 + clear * t, hold=lambda p, n, t: 1.); put(C, S, line, n, width * rng.uniform(.8, 1.2), rng.choice(strips), np.linspace(.84, .96, steps + 1), rng, .5, v=(.05, 1.), taper=.6, even=True)

def clean(p, F):
    """A barber's line behind the ears and across the nape."""
    return p[:, 1] > F.eye[1] - np.interp(p[:, 2], [-.10, -.075, -.03, 0], [.070, .058, .012, .012])

def side_part(S, rng):
    C, F = Cards(), S.F; top_y = F.eye[1] + .058; part = .030; crown = np.array([.012, F.top, -.050])
    upper = lambda p: (p[:, 1] > top_y + .014 * smoothstep(.02, -.06, p[:, 2]) + 0) & (p[:, 2] > -.085)
    down = lambda p: np.array([0, -1., -.55 if p[2] > -.03 else -.1])
    undercut(C, S, rng, lambda p: (p[:, 1] < top_y + .022) & clean(p, F), 1500, .0037, lambda r: .009 + .017 * smoothstep(F.eye[1] - .01, top_y + .02, r[1]), down, width=.0056, clear=.0036, strips=(4, 5, 3))
    for layer, (count, gap, L0, high, shade) in enumerate(((210, .0088, .062, .010, .62), (190, .0092, .078, .017, .82), (130, .0110, .088, .023, 1.))):
        for r in S.roots(count, upper, gap, rng):
            s = -1. if r[0] < part + rng.normal() * .004 else 1.; ahead = smoothstep(-.02, .075, r[2]); L = L0 * rng.uniform(.82, 1.12) * (1 if s < 0 else .62) * (.75 + .35 * ahead); bend = rng.normal() * .16
            want = lambda p, n, t: np.array([s * (.78 + .5 * t), .5 * (1 - t) * ahead - .55 * t, -.62 - .35 * t + .62 * ahead * (1 - t)**2 + bend])
            lift = lambda t: .0015 + high * (math.sin(min(t * 1.12, 1) * math.pi)**.75 * .82 + .12 * t) * (.45 + .75 * ahead) * (1 if s < 0 else .5)
            line, n = S.grow(r, L, 8, want, lift); put(C, S, line, n, .015 * rng.uniform(.75, 1.2), rng.choice((0, 0, 1, 1, 2, 3)) if layer < 2 else rng.choice((1, 2, 3, 3, 4)), shade * np.interp(np.linspace(0, 1, 9), [0, .25, 1], [.62, .92, 1]), rng, .30)
    return C

def long(S, rng):
    """Centre-parted to the crown, falling in soft waves to the collarbone."""
    C, F = Cards(), S.F; part = .010; floor = F.eye[1] - (.176 if S.body == 0 else .168); whorl = np.array([part, F.top, -.052]); ear = F.eye[1] - .012
    def steer(p, s, t, phase, wave):
        """Away from the parting in front, away from the whorl behind, then down."""
        behind = smoothstep(-.030, -.075, p[2]); away = unit((p - whorl) * [1, 0, 1] + [1e-5, 0, -1e-5]); fall = smoothstep(.042, .080, abs(p[0]))
        front = np.array([s * (1.2 - 1.15 * fall), -.40 - 1.3 * fall, -.50 * smoothstep(.03, .085, p[2]) * (1.1 - t)]); back = away * .45 + np.array([0, -1.1, 0]); out = front * (1 - behind) + back * behind
        if p[1] < ear: out = np.array([s * (.06 - .22 * t) * (1 - behind), -1., .05 * (p[2] > 0) + .04 * behind])
        curl = math.sin(p[1] * 78 + phase) * wave * smoothstep(ear + .03, floor + .03, p[1]); return out + np.array([away[0], 0, away[2]]) * curl * .34 + np.cross([0, 1., 0], away) * curl * .20
    def lock(r, s, L, K, high, width, strip, shade, roll, clear=.066):
        phase = round(math.atan2(r[0], r[2]) * 5) * 1.7 + rng.normal() * .5; wave = rng.uniform(.6, 1.2); hold = lambda p, n, t: 1. - smoothstep(ear + .016, ear - .016, p[1]); lift = lambda t: .0016 + high * smoothstep(0, .22, t) + .005 * smoothstep(.5, 1, t)
        line, n = S.grow(r, L, K, lambda p, n, t: steer(p, s, t, phase, wave), lift, hold); m = (line[:, 2] > .035) & (line[:, 1] < F.eye[1] + .045); line[m, 0] = s * np.maximum(np.abs(line[m, 0]), clear)   # keep eyes and mouth clear
        put(C, S, line, n, width, strip, shade * np.interp(np.linspace(0, 1, K + 1), [0, .15, 1], [.72, .92, 1]), rng, roll)
    for layer, (count, gap, high, shade) in enumerate(((330, .0102, .0040, .52), (300, .0104, .0088, .76), (230, .0114, .0135, 1.))):
        for r in S.roots(count, lambda p: p[:, 1] > F.eye[1] - (.055 if layer == 0 else .020), gap, rng):
            s = 1. if r[0] > part + rng.normal() * .002 else -1.; L = (r[1] - floor + rng.normal() * .011 - layer * .009) * 1.03 + .050 * smoothstep(.09, 0, abs(r[0] - part)); lock(r, s, L, 13, high, .0165 * rng.uniform(.75, 1.25), rng.choice((0, 0, 1, 1, 2)) if layer < 2 else rng.choice((1, 2, 2, 3, 4)), shade, .20, .066 + .005 * layer)
    for r in S.roots(70, lambda p: np.abs(p[:, 0] - part) < .012, .006, rng, .3): lock(r, 1. if r[0] > part else -1., .10, 7, .006, .010, 3, .9, .15)   # soften the parting
    for r in S.roots(44, lambda p: p[:, 1] > F.eye[1] + .03, .02, rng): lock(r, 1. if r[0] > part else -1., r[1] - floor - .01, 12, .020, .013, 5, 1., .5, .072)   # loose, sunlit strays
    return C

def buns(S, rng):
    C, F = Cards(), S.F; R = .0335; hub = np.array([.066, F.top + .006, -.046])
    for layer, (count, gap, high, shade) in enumerate(((330, .0098, .0022, .60), (300, .0102, .0046, .86), (110, .015, .0070, 1.))):
        for r in S.roots(count, lambda p: p[:, 1] > -9, gap, rng):
            s = 1. if r[0] > rng.normal() * .0015 else -1.; goal = hub * [s, 1, 1]; q, n0, _ = S.near(goal); L = np.linalg.norm(r - q) * 1.09 + .006; K = 7
            line, n = S.grow(r, L, K, lambda p, n, t: unit(q - p) + np.array([0, .10, 0]) * (1 - t), lambda t: .0010 + high * smoothstep(0, .35, t) + .008 * smoothstep(.72, 1, t)); d = np.linalg.norm(line - q, axis=1); stop = max(int(np.argmin(d)) + 1, 3); line, n = line[:stop], n[:stop]
            put(C, S, line, n, .0135 * rng.uniform(.8, 1.15), rng.choice((0, 0, 1, 1, 2)) if layer < 2 else rng.choice((3, 3, 4)), shade * np.interp(np.linspace(0, 1, stop), [0, .3, 1], [.70, .95, .88]), rng, .16, taper=.45)
    for s in (1., -1.):   # each bun is hair wound around itself, not a ball
        # The combing target sits above the crown. Wind the bun at the point
        # where the locks actually gather, with its inner coils in the roots.
        root, _, _ = S.near(hub * [s, 1, 1])
        axis = unit(np.array([s * .62, .74, -.26])); u = unit(np.cross(axis, [0, 0, 1.])); w = np.cross(axis, u)
        c = root + axis * R * .56
        for i in range(120):
            lat = rng.uniform(-.75, 1.25); a0 = rng.uniform(0, 6.283); span = rng.uniform(1.5, 2.5); inner = i < 45; K = 8; line, nn = [], []
            for t in np.linspace(0, 1, K):
                a = a0 + span * t; phi = lat + .42 * math.sin(t * 3.14) * (1 if i % 2 else -1) + .30 * (t - .5); rr = R * (.86 if inner else 1.) * (1 + .055 * math.sin(3 * a + lat * 5)); flat = math.cos(phi); d = (u * math.cos(a) + w * math.sin(a)) * flat + axis * math.sin(phi) * .82; line.append(c + d * rr); nn.append(unit(d))
            line, nn = np.array(line), np.array(nn); along = unit(np.gradient(line, axis=0)); C.add(line, unit(np.cross(nn, along)), nn, .0145 * rng.uniform(.8, 1.2), rng.choice((0, 0, 1, 1, 2)) if inner or i < 100 else 4, (.55 if inner else .95) * np.interp(np.linspace(0, 1, K), [0, .5, 1], [.78, 1, .78]), rng.random(), taper=.2, flip=rng.random() < .5)
        for i in range(14):   # escaped ends
            d = unit(rng.normal(size=3) + axis * .6); o = c + d * R * .92; bend = unit(rng.normal(size=3) + [0, -.4, 0]); line = np.array([o + d * k * .018 + bend * k * k * .014 for k in np.linspace(0, 1, 5)]); C.add(line, np.cross(d, bend), d, .012, 5, 1., rng.random())
        for i in range(9):   # locks left loose to frame the face
            r = np.array([s * (.054 + rng.normal() * .005), F.eye[1] + .062 + rng.normal() * .005, .060]); q, n0, _ = S.near(r); L = rng.uniform(.085, .135); ph = rng.uniform(0, 6)
            line, n = S.grow(q, L, 9, lambda p, n, t: np.array([s * (.62 - .9 * t), -.75 - t * .5, .28 * (1 - t) - .12 + .22 * math.sin(t * 7 + ph)]), lambda t: .003 + .007 * math.sin(min(t * 1.4, 1) * 1.57), lambda p, n, t: 1. - smoothstep(F.eye[1] + .02, F.eye[1] - .01, p[1])); m = line[:, 1] < F.eye[1] + .030; line[m, 0] = s * np.maximum(np.abs(line[m, 0]), .064); put(C, S, line, n, .0125 * rng.uniform(.7, 1.1), rng.choice((2, 3, 4)), np.linspace(.75, 1, 10), rng, .5, taper=.6)
    undercut(C, S, rng, lambda p: scalp(p, F, .003) < .97, 150, .0070, lambda r: .016, lambda p: unit(hub * [np.sign(p[0]) or 1, 1, 1] - p), width=.010, clear=.004, strips=(5, 7, 4))
    return C

def cropped(S, rng):
    C, F = Cards(), S.F; ahead = lambda p: np.array([0, -.25 if p[1] < F.eye[1] + .07 else .1, .55]) if p[1] > F.eye[1] + .06 else np.array([0, -1., -.25])
    undercut(C, S, rng, lambda p: (p[:, 1] < F.eye[1] + .062) & clean(p, F), 1500, .0037, lambda r: .0095, ahead, width=.0054, clear=.0026, strips=(4, 5))
    undercut(C, S, rng, lambda p: p[:, 1] >= F.eye[1] + .056, 1500, .0040, lambda r: .015 + .003 * smoothstep(-.05, .06, r[2]), ahead, width=.0060, tilt=.9, clear=.0084, strips=(4, 5, 3))
    return C

STYLES = (side_part, long, buns, cropped)
def forge(body, which):
    S = Scalp(body); neck = S.names.index('neck_01'); skull = S.names.index('Head')
    def weights(pos):
        k = .55 * smoothstep(S.F.chin + .01, S.F.chin - .09, pos[:, 1]); b = np.zeros((len(pos), 4), int); b[:, 0] = skull; b[:, 1] = neck; w = np.zeros((len(pos), 4)); w[:, 0] = 1 - k; w[:, 1] = k; return b, w
    for i in map(int, which): print('FORGED hair', body, i, meshio.write(f'hair_{body}_{i}', [STYLES[i](S, np.random.default_rng(100 + i)).surface(S.names, weights)], 'people'), 'triangles')
