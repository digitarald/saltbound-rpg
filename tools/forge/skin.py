"""Bakes skin from the forged form: pigment, blood, hair density and oil in one
map; pores, creases, occlusion and thinness in the other.  python3 skin.py 0|1
Run after:  blender ... people.py -- head 0|1"""
import sys, json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree
from noise3 import gnoise, unit, smoothstep
from face import *
PAINT = ('T_Superhero_Male_Dark', 'T_Superhero_Female_Dark_BaseColor'), ('T_Superhero_Male_Normal', 'T_Superhero_Female_Normal')
SOURCES = meshio.ROOT / 'tools/forge/sources/characters'; SIZE = 2048

def raster(uv, tri, *fields):
    """Interpolate vertex fields over the UV page, with a gutter."""
    H = np.zeros((SIZE, SIZE), bool); out = [np.zeros((SIZE, SIZE, f.shape[1]), np.float32) for f in fields]; P = uv * SIZE - .5
    for t in tri:
        a, b, c = P[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, SIZE - 1), min(y1, SIZE - 1); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9 or x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); v = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; w = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d
        m = (v > -.02) & (w > -.02) & (v + w < 1.02); yy, xx = Y[m], X[m]; v, w = v[m][:, None], w[m][:, None]; H[yy, xx] = True
        for o, f in zip(out, fields): o[yy, xx] = f[t[0]] * (1 - v - w) + f[t[1]] * v + f[t[2]] * w
    return H, out

def sample(image, uv):
    h, w = image.shape[:2]; x = np.clip(uv[:, 0] * w - .5, 0, w - 1.001); y = np.clip(uv[:, 1] * h - .5, 0, h - 1.001); i, j = x.astype(int), y.astype(int); fx, fy = (x - i)[:, None], (y - j)[:, None]
    return image[j, i] * (1 - fx) * (1 - fy) + image[j, i + 1] * fx * (1 - fy) + image[j + 1, i] * (1 - fx) * fy + image[j + 1, i + 1] * fx * fy

def bake(body):
    bones, parts = load(body); F = Face(body, parts); f = np.load(PEOPLE / f'form_{body}.npz'); fine = {k: f[k] for k in ('pos', 'nrm', 'uv', 'old', 'idx', 'part')}; up, low = f['up'], f['low']
    # ---- skin
    mask, (P, N, O) = raster(fine['uv'], fine['idx'], fine['pos'], fine['nrm'], fine['old']); handmask, _ = raster(fine['uv'], fine['idx'][fine['part'] == 1])
    p = P[mask].astype(float); q = mirror(p); n = N[mask]; hand = handmask[mask]
    paint = sample(np.asarray(Image.open(SOURCES / f'{PAINT[0][body]}.png').convert('RGB'), np.float32) / 255, O[mask]); rel = sample(np.asarray(Image.open(SOURCES / f'{PAINT[1][body]}.png').convert('RGB'), np.float32) / 255 * 2 - 1, O[mask])
    y = p[:, 1] - F.lift; front = smoothstep(.02, .06, p[:, 2]) * ~hand
    lx = q[:, 0] / (.0265 if body == 0 else .0245); ly = p[:, 1] - F.lip
    # lips: cupid's bow above, fuller curve below
    bow = (.0072 + .0014 * np.exp(-((lx - .28) / .2)**2) - .0014 * np.exp(-(lx / .12)**2)) * np.sqrt(np.clip(1 - lx**1.7, 0, 1)); full = (.0098 if body == 0 else .0104) * np.sqrt(np.clip(1 - lx**2.2, 0, 1))
    lips = np.where(ly > 0, smoothstep(.0016, -.0006, ly - bow), smoothstep(.0020, -.0006, -ly - full)) * smoothstep(1.06, .92, lx) * front
    red = (paint[:, 0] - paint[:, 1]) / np.maximum(paint.sum(1), .05)
    ear = blob(q, np.array([.087, F.eye[1] - .022, -.008]), np.array([.017, .036, .026])) * ~hand
    lid_u = np.full(len(p), 1.); lid_l = lid_u.copy(); near = (np.linalg.norm(q - F.eye, axis=1) < .036) & ~hand
    lid_u[near] = cKDTree(up).query(q[near])[0]; lid_l[near] = cKDTree(low).query(q[near])[0]; lid = np.minimum(lid_u, lid_l)
    mott = gnoise(p, .020, 3, 4); fine_m = gnoise(p, .0032, 9, 3); patch = gnoise(p, .055, 13, 3)
    blood = .15 + .055 * mott + .05 * patch
    blood += .44 * blob(q, np.array([.043, F.nose[1] + .006, .068]), np.array([.024, .019, .040])) + .40 * blob(q, F.nose + [0, .000, -.006], np.array([.017, .013, .022]))
    blood += .22 * blob(q, np.array([0, F.chin + .012, .075]), np.array([.018, .012, .03])) + .42 * ear + .30 * np.exp(-(lid / .0045)**2) + .10 * blob(q, np.array([0, F.eye[1] + .060, .08]), np.array([.05, .025, .06]))
    blood = np.where(hand, .34 + .12 * mott + .8 * np.clip(red - .13, 0, .3), blood); blood = blood * (1 - lips) + lips * (.80 + .10 * mott)
    lum = .5 + .024 * mott + .014 * fine_m + .024 * patch
    lum -= .10 * np.exp(-(lid_u / .0024)**2) + .055 * np.exp(-(lid_l / .0050)**2) + .05 * blob(q, F.eye + [-.004, -.014, .012], np.array([.012, .005, .02])) + lips * .055
    lum += .035 * blob(q, np.array([0, F.eye[1] + .055, .08]), np.array([.045, .03, .06])) + .03 * blob(q, F.nose + [0, .022, 0], np.array([.006, .022, .03]))
    lum -= .10 * smoothstep(.0011, .0002, np.abs(ly + .0002 * np.cos(lx * 5))) * smoothstep(1.02, .9, lx) * front
    # sparse moles and freckles over nose and cheeks
    cell = np.floor(p / .0042).astype(np.int64); rnd = lambda k: ((cell[:, 0] * 73856093 ^ cell[:, 1] * 19349663 ^ cell[:, 2] * 83492791 ^ k * 9176) % 10007) / 10007.
    centre = (cell + .3 + .4 * np.stack([rnd(1), rnd(2), rnd(3)], 1)) * .0042; spot = smoothstep(1., .35, np.linalg.norm(p - centre, axis=1) / (.0005 + .0006 * rnd(4)))
    freckle = blob(q, np.array([.024, F.nose[1] + .018, .085]), np.array([.038, .016, .05])); lum -= spot * (rnd(5) < .025 + (.30 if body else .12) * freckle) * (.030 + .045 * rnd(6)) * (1 - lips)
    inside = (lx < 1.) * (np.abs(ly) < .0085) * smoothstep(.0830 - .014 * lx**2, .0790 - .014 * lx**2, p[:, 2]) * (p[:, 2] > .02)
    lum = lum * (1 - inside) + .20 * inside; blood = np.maximum(blood, inside)
    hair = scalp(p, F, .007) * ~hand * (1 - ear)
    if body == 0:   # a day of stubble on jaw, chin and lip
        jaw = smoothstep(F.lip + .030, F.lip + .004, p[:, 1] + .35 * np.maximum(q[:, 0] - .035, 0) * -1.2) * smoothstep(F.chin - .020, F.chin - .004, p[:, 1]) * smoothstep(-.035, .015, p[:, 2]) * smoothstep(.95, 1.35, np.maximum(lx, np.abs(ly - .001) / .011))
        jaw *= 1 - .75 * blob(q, np.array([.042, F.lip + .018, .06]), np.array([.02, .016, .05])); hair = np.maximum(hair, jaw * (.30 + .10 * mott) * ~hand)
    oil = .36 + .10 * patch + .26 * blob(q, np.array([0, F.eye[1] + .045, .08]), np.array([.045, .035, .06])) + .34 * blob(q, F.nose + [0, .008, 0], np.array([.014, .024, .03])) + .16 * blob(q, np.array([.045, F.nose[1] + .028, .07]), np.array([.016, .010, .04])) + .20 * np.exp(-(lid / .0022)**2)
    oil = oil * (1 - lips) + lips * (.80 + .1 * fine_m); oil *= (1 - .5 * np.minimum(hair, 1)) * (1 - inside)
    color = np.zeros((SIZE, SIZE, 4), np.float32); color[mask] = np.c_[np.clip(lum, 0, 1), np.clip(blood, 0, 1), np.clip(hair, 0, 1), np.clip(oil, 0, 1)]
    # ---- relief, in metres, evaluated on the page and in space
    rng = np.random.default_rng(4 + body); white = rng.normal(size=(SIZE, SIZE)).astype(np.float32); band = lambda a, b: (lambda z: z / z.std())(gaussian_filter(white, a) - gaussian_filter(white, b))
    texel = np.full((SIZE, SIZE), .00028, np.float32); dPx = np.linalg.norm(np.gradient(P, axis=1), axis=2); dPy = np.linalg.norm(np.gradient(P, axis=0), axis=2); inner = distance_transform_edt(mask) > 1.5
    size = np.where(inner, np.maximum(np.minimum(dPx, .001), np.minimum(dPy, .001)), .00028)
    pores = -np.clip(band(1.1, 2.6) - .55, 0, 2.2)[mask] * .000036; leather = band(1.6, 5.)[mask] * .0000085 + band(4, 12)[mask] * .000022
    amount = .55 + .9 * blob(q, np.array([.026, F.nose[1] + .004, .09]), np.array([.030, .020, .04])) + .3 * blob(q, np.array([0, F.eye[1] + .05, .08]), np.array([.05, .03, .06])) - .3 * np.exp(-(lid / .009)**2)
    h = pores * amount + leather
    crease = np.sin(p[:, 0] * 2 * np.pi / .0019 + gnoise(p, .004, 21, 2) * 3.2) * .5 + np.sin(p[:, 0] * 2 * np.pi / .0031 + gnoise(p, .006, 22, 2) * 3) * .5
    h = h * (1 - lips) + lips * (crease * .000062 + leather * .8)
    brow_y = F.eye[1] + .050; lines = np.sin((p[:, 1] - brow_y + gnoise(p, .03, 23, 2) * .004) * 2 * np.pi / .0105); h += np.clip(lines - .82, 0, 1) * -.00018 * blob(q, np.array([0, brow_y, .08]), np.array([.045, .018, .05]))
    crow = np.linalg.norm(q[:, :2] - (F.eye[:2] + [.021, -.001]), axis=1); ang = np.arctan2(p[:, 1] - F.eye[1], q[:, 0] - F.eye[0] - .010); h += np.clip(np.cos(ang * 9) - .80, 0, 1) * -.00035 * np.exp(-((crow - .006) / .006)**2) * (np.abs(ang) < 1.0) * ~hand
    stub = rng.random(len(p)) < .05; h += stub * np.minimum(hair, 1) * .00005
    height = np.zeros((SIZE, SIZE), np.float32); height[mask] = h; gy, gx = np.gradient(height); normal = np.stack([-gx / size, -gy / size], 2)[mask] * inner[mask][:, None]
    # keep only the sculptor's fine detail; broad form now comes from geometry
    page = np.zeros((SIZE, SIZE, 2), np.float32); page[mask] = rel[:, :2] * [1, -1]; w = gaussian_filter(mask.astype(np.float32), 26); low_f = np.stack([gaussian_filter(page[..., k], 26) / np.maximum(w, .05) for k in (0, 1)], 2)
    normal += np.clip((page - low_f)[mask], -.55, .55) * (.80 * front + .25)[:, None] * ~hand[:, None]
    shade = np.ones(len(p)); concave = np.clip(-(gaussian_filter(height, 3)[mask] - h) * 9000, 0, .4); shade -= concave * .6
    shade -= .34 * np.exp(-(lid / .0032)**2) + .50 * smoothstep(.0024, .0004, np.abs(ly)) * smoothstep(1.05, .9, lx) * front
    shade -= .65 * np.clip(-(n[:, 1]) - .35, 0, 1) * blob(q, F.nose + [.007, -.010, -.010], np.array([.006, .006, .012])) * 1.4 + .30 * blob(q, np.array([.080, F.eye[1] - .024, .000]), np.array([.007, .016, .012]))
    shade -= .28 * smoothstep(F.chin + .004, F.chin - .035, p[:, 1]) * smoothstep(.07, -.02, p[:, 2]) * ~hand
    shade *= 1 - .8 * inside
    thin = np.clip(1.2 * ear + .55 * blob(q, F.nose + [.010, -.004, -.010], np.array([.006, .007, .012])) + hand * .35 + .12, 0, 1)
    detail = np.zeros((SIZE, SIZE, 4), np.float32); detail[mask] = np.c_[np.clip(shade, .1, 1), np.clip(.5 - normal[:, 1] * .5, 0, 1), thin, np.clip(.5 + normal[:, 0] * .5, 0, 1)]
    far = distance_transform_edt(~mask, return_distances=False, return_indices=True)
    for a, name in ((color, 'color'), (detail, 'detail')):
        page = Image.fromarray((a[far[0], far[1]] * 255 + .5).astype(np.uint8), 'RGBA')
        # Pigment is soft but block compression blotches it: half size, lossless.
        if name == 'color': page = page.resize((SIZE // 2, SIZE // 2), Image.BOX)
        page.save(TEX / f'skin_{body}_{name}.png', optimize=True)
    print('BAKED skin', body, f'{mask.mean():.0%} of page')

if __name__ == '__main__': bake(int(sys.argv[1]))
