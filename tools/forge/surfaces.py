#!/usr/bin/env python3
"""Forge the shared PBR surface library: twelve tileable 1K layers.

Each layer becomes two images: <n>_a (albedo RGB, height A) and
<n>_b (normal XY, roughness, occlusion). pack.gd turns them into two
Texture2DArrays, so all world materials share the same two samplers.
Scanned CC0 Poly Haven sources are regraded; the rest is synthesised.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'tools/forge/sources'
OUT = ROOT / '.build/forge/surfaces'; OUT.mkdir(parents=True, exist_ok=True)
S = 1024
v, u = np.meshgrid(np.arange(S) / S, np.arange(S) / S, indexing='ij')

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def noise(freq, seed, octaves=5, gain=.5, ridged=False, stretch=(1, 1), warp=None):
    uu, vv = (u, v) if warp is None else (u + warp[0], v + warp[1])
    out = np.zeros((S, S)); amp, norm = 1.0, 0.0
    fu, fv = int(freq * stretch[0]), int(freq * stretch[1])
    for o in range(octaves):
        r = np.random.default_rng(seed * 131 + o)
        a = r.random((max(fv, 1), max(fu, 1))) * 2 * np.pi
        gx, gy = np.cos(a), np.sin(a)
        x, y = uu * fu, vv * fv
        ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - ix, y - iy
        sx, sy = fx**3 * (fx * (fx * 6 - 15) + 10), fy**3 * (fy * (fy * 6 - 15) + 10)
        def g(p, q):
            jx, jy = (ix + p) % fu, (iy + q) % fv
            return gx[jy, jx] * (fx - p) + gy[jy, jx] * (fy - q)
        n = ((g(0, 0) * (1 - sx) + g(1, 0) * sx) * (1 - sy) + (g(0, 1) * (1 - sx) + g(1, 1) * sx) * sy) * 1.5
        if ridged: n = 1 - 2 * np.abs(n)
        out += n * amp; norm += amp; amp *= gain; fu *= 2; fv *= 2
        if fu > S // 2 or fv > S // 2: break
    return out / norm

def cells(points, k=2, warp=None):
    """Periodic Worley distances. points in 0..1, returns distances and ids."""
    tiled = np.concatenate([points + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)])
    uu, vv = (u, v) if warp is None else (u + warp[0], v + warp[1])
    d, i = cKDTree(tiled).query(np.stack([uu.ravel(), vv.ravel()], -1), k=k)
    return d.reshape(S, S, k), (i % len(points)).reshape(S, S, k)

def scatter(rng, count, gap):
    pts = []
    for _ in range(count * 14):
        p = rng.random(2)
        if all(np.hypot(*(np.abs(p - q) - np.round(np.abs(p - q)))) > gap for q in pts): pts.append(p)
        if len(pts) >= count: break
    return np.array(pts)

def blur(x, s): return ndi.gaussian_filter(x, s, mode='wrap')
def ramp(t, stops):
    t = np.clip(t, 0, 1); pos = [s[0] for s in stops]
    return np.stack([np.interp(t, pos, [s[1][c] for s in stops]) for c in range(3)], -1)
def mix(a, b, t): return a + (b - a) * (t[..., None] if np.ndim(t) == 2 else t)
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])

def emit(name, albedo, height, rough, bump, ao_gain=1.0, normal=None):
    height = (height - height.min()) / max(float(np.ptp(height)), 1e-6)
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * .5 * bump
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * .5 * bump
    if normal is not None: gx, gy = gx - normal[0], gy - normal[1]
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)        # OpenGL +Y
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ao = np.ones_like(height)
    for s, w in ((2, .7), (6, .9), (18, .8)): ao -= np.clip(blur(height, s) - height, 0, 1) * w * ao_gain * 2.2
    ao = np.clip(ao, .12, 1)
    a = np.concatenate([np.clip(albedo, 0, 1), height[..., None]], -1)
    b = np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, np.clip(rough, .04, 1), ao], -1)
    Image.fromarray((a * 255).astype(np.uint8), 'RGBA').save(OUT / (name + '_a.png'))
    Image.fromarray((np.clip(b, 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT / (name + '_b.png'))
    print(name, 'albedo mean', np.round(albedo.mean((0, 1)), 2))

def scan(folder):
    base = np.asarray(Image.open(SRC / folder / 'basecolor.jpg').convert('RGB').resize((S, S), Image.LANCZOS)) / 255.
    nor = np.asarray(Image.open(SRC / folder / 'normal_gl.jpg').convert('RGB').resize((S, S), Image.LANCZOS)) / 127.5 - 1
    rough = np.asarray(Image.open(SRC / folder / 'roughness.jpg').convert('L').resize((S, S), Image.LANCZOS)) / 255.
    z = np.maximum(nor[..., 2], .3)
    slope = (nor[..., 0] / z, -nor[..., 1] / z)
    # integrate the normal field periodically for a consistent height channel
    fx, fy = np.fft.fftfreq(S), np.fft.fftfreq(S); FX, FY = np.meshgrid(fx, fy)
    p, q = np.fft.fft2(-slope[0]), np.fft.fft2(-slope[1])
    den = (2 * np.pi)**2 * (FX**2 + FY**2); den[0, 0] = 1
    h = np.real(np.fft.ifft2((-1j * 2 * np.pi * FX * p - 1j * 2 * np.pi * FY * q) / den))
    h -= blur(h, 90); lo, hi = np.percentile(h, [1, 99]); h = np.clip((h - lo) / (hi - lo), 0, 1)
    lum = base @ [.3, .59, .11]
    return base, slope, rough, h, lum

rng = np.random.default_rng(77)
warp = (noise(4, 1, 4) * .03, noise(4, 2, 4) * .03)

# 0 meadow soil: scanned litter, regraded to dry Aegean grass ----------------
base, sl, ro, h, lum = scan('sparse_grass')
flat = np.clip(.5 + (lum - blur(lum, 60)) * 3.0, 0, 1)
green = np.clip((base[..., 1] - base[..., 0]) * 6 + .42, 0, 1) * smooth(-.5, .4, noise(5, 3, 3))
soil = ramp(flat, [(0, rgb('3d3022')), (.45, rgb('73603f')), (.75, rgb('a38f62')), (1, rgb('d2c294'))])
turf = ramp(flat, [(0, rgb('2c3517')), (.45, rgb('57652c')), (.8, rgb('8b9250')), (1, rgb('c3bb7c'))])
emit('00_meadow', mix(soil, turf, np.clip(green * 1.15, 0, 1)), h * .7 + flat * .3, .88 + .1 * (1 - flat), 5, .7, (sl[0] * .8, sl[1] * .8))

# 1 path: packed earth with embedded pebbles ----------------------------------
dust = noise(7, 11, 6); H = .22 + dust * .10 + noise(60, 12, 3) * .03
col = ramp(.5 + dust * .9 + noise(90, 13, 2) * .3, [(0, rgb('6d5a41')), (.5, rgb('9c8562')), (1, rgb('c8b48c'))]); r_ = np.full((S, S), .93)
for size, count, seed in ((.034, 95, 1), (.017, 420, 2), (.0085, 1500, 3)):
    g = np.random.default_rng(seed); pts = g.random((count, 2)); d, i = cells(pts, 1, (noise(24, 14 + seed, 2) * size * .5, noise(24, 24 + seed, 2) * size * .5))
    rad = size * (.55 + .5 * g.random(count))[i[..., 0]]; q = d[..., 0] / rad
    dome = np.sqrt(np.clip(1 - q**2, 0, 1)); keep = (g.random(count) < .72)[i[..., 0]]
    m = smooth(1.0, .84, q) * keep; tone = g.random(count)[i[..., 0]]; hue = g.random(count)[i[..., 0]]
    stone = mix(ramp(tone, [(0, rgb('6f665a')), (.5, rgb('a99d88')), (1, rgb('ddd2bb'))]), rgb('b08a63'), smooth(.7, .95, hue) * .6)
    stone *= (.86 + .2 * noise(70, 40 + seed, 3))[..., None]
    H = np.maximum(H, (H * .5 + dome * size * 9.5 + .1) * m + H * (1 - m)); col = mix(col, stone, m); r_ = r_ * (1 - m) + .72 * m
emit('01_path', col, H, r_, 16, 1.0)

# 2 sand: wind ripples, grains, shell flecks ----------------------------------
rip = np.sin((v * 13 + noise(3, 21, 3) * .9 + u * 2) * 2 * np.pi); rip = (1 - np.abs(rip))**1.3 * smooth(-.35, .3, noise(3, 22, 3))
grain = np.random.default_rng(5).random((S, S)); grain = blur(grain, .7); grain = (grain - grain.mean()) / grain.std()
col = ramp(.5 + noise(6, 23, 5) * .5 + grain * .09 + rip * .06, [(0, rgb('a98f69')), (.5, rgb('d3bd94')), (1, rgb('efe0bd'))])
fleck = smooth(2.7, 3.1, grain); col = mix(col, rgb('f6efe0'), fleck * .8); col = mix(col, rgb('6b5a48'), smooth(-2.8, -3.2, grain) * .7)
emit('02_sand', col, rip * .5 + noise(9, 24, 5) * .5 + grain * .02, .9 - fleck * .4, 12, .35)

# 3 cliff limestone: scanned rock wall regraded and fractured -----------------
base, sl, ro, h, lum = scan('rock_wall_02')
tone = np.clip(.5 + (lum - blur(lum, 40)) * 2.7 + noise(4, 31, 5) * .32, 0, 1)
crack = noise(5, 32, 5, .55, True, warp=warp); crack = smooth(.80, .95, crack)
col = ramp(tone, [(0, rgb('5b5145')), (.35, rgb('978a75')), (.65, rgb('c2b59b')), (1, rgb('ebe2cd'))])
col = mix(col, rgb('b98a57'), smooth(.12, .5, noise(6, 33, 4)) * .42); col = mix(col, rgb('7d8078'), smooth(.1, .5, noise(5, 34, 4)) * .4)
lichen = smooth(.35, .55, noise(22, 35, 4) + noise(5, 36, 2) * .5); col = mix(col, rgb('c9b56b'), lichen * .35)
col = col * (1 - crack * .5)[..., None]
emit('03_cliff', col, h * .75 + noise(9, 37, 6, .55, True) * .25 - crack * .45, .84 + .12 * (1 - tone), 9, .9, (sl[0] * 1.3, sl[1] * 1.3))

# 4 dressed limestone / marble: tooling, pits, faint veins --------------------
vein = noise(3, 41, 6, .55, True, warp=(noise(3, 42, 4) * .08, noise(3, 43, 4) * .08)); vein = smooth(.72, .97, vein)
pits = smooth(.36, .62, noise(46, 44, 3)) * smooth(-.25, .35, noise(5, 45, 3)); tool = noise(20, 46, 3, stretch=(1, 7)) * .5
tone = .55 + noise(4, 47, 6) * .55 + tool * .10
col = ramp(tone, [(0, rgb('b1a48c')), (.5, rgb('d8cdb6')), (1, rgb('f1eadb'))]); col = mix(col, rgb('9a917f'), vein * .35)
col = mix(col, rgb('7f725c'), pits * .55); col = mix(col, rgb('c6a679'), smooth(.15, .55, noise(4, 48, 4)) * .35)
emit('04_limestone', col, .6 + noise(8, 49, 6) * .18 + tool * .05 - pits * .45 - vein * .05, .66 + pits * .25 + noise(9, 50, 4) * .1, 11, .8)

# 5 limewashed plaster: trowel sweeps, hairline cracks, patched ground --------
trowel = noise(6, 51, 5, .5, stretch=(1, 2), warp=(noise(3, 52, 3) * .10, noise(3, 53, 3) * .10))
hair = smooth(.93, .985, noise(5, 54, 5, .5, True, warp=warp)) * smooth(0, .4, noise(3, 55, 2))
chip = smooth(.42, .50, noise(7, 56, 5) + noise(3, 57, 2) * .35)
col = ramp(.6 + trowel * .5 + noise(40, 58, 3) * .08, [(0, rgb('cfc3ac')), (.55, rgb('e9e1d1')), (1, rgb('f8f4ea'))])
col = mix(col, rgb('c8ad85'), chip * .75); col = mix(col, rgb('8d7f6a'), hair * .6)
emit('05_plaster', col, .6 + trowel * .28 + noise(70, 59, 2) * .03 - chip * .32 - hair * .2, .86 - trowel * .06, 10, .6)

# 6 weathered timber, grain along U -------------------------------------------
gw = noise(3, 61, 3, stretch=(1, 3)) * .035
grainw = noise(9, 62, 6, .6, stretch=(1, 24), warp=(gw * 0, gw)); fib = noise(24, 63, 3, .6, stretch=(1, 10), warp=(gw * 0, gw))
check = smooth(.62, .9, noise(3, 64, 4, .55, True, stretch=(1, 14), warp=(gw * 0, gw))) * smooth(-.1, .4, noise(4, 65, 3))
col = ramp(.5 + grainw * .65 + fib * .35, [(0, rgb('46382a')), (.4, rgb('7a664d')), (.7, rgb('a08b6c')), (1, rgb('c8b796'))])
col = mix(col, rgb('9a978c'), smooth(-.1, .5, noise(4, 66, 4)) * .42); col *= (1 - check * .62)[..., None]
emit('06_timber', col, .6 + grainw * .3 + fib * .2 - check * .6, .8 + check * .1, 14, .9)

# 7 terracotta ----------------------------------------------------------------
sm = noise(5, 71, 6); wheel = noise(3, 72, 3, stretch=(1, 14))
col = ramp(.5 + sm * .7 + wheel * .2, [(0, rgb('8a4b30')), (.5, rgb('bd7449')), (1, rgb('dda376'))])
col = mix(col, rgb('d9c6a4'), smooth(.2, .55, noise(8, 73, 5)) * .5); col = mix(col, rgb('4c3a2c'), smooth(.3, .6, noise(11, 74, 5)) * .38)
emit('07_terracotta', col, .5 + sm * .2 + wheel * .12 + noise(60, 75, 3) * .06, .84 + sm * .1, 9, .6)

# 8 celestial bronze with verdigris in the lows (metal mask lives in height) --
ham = scatter(rng, 260, .035); d, i = cells(ham, 1); dent = np.clip(1 - d[..., 0] / .045, 0, 1)**2
pat = smooth(.12, .5, noise(6, 81, 6) + noise(26, 82, 3) * .3); scr = smooth(.7, .95, noise(4, 83, 4, .6, True, stretch=(6, 1)))
col = mix(ramp(.5 + noise(7, 84, 5) * .6, [(0, rgb('8f6a37')), (.5, rgb('c79a55')), (1, rgb('f0cd8c'))]), rgb('5f9a86'), pat * .55)
emit('08_bronze', col, .8 - dent * .22 - pat * .3 - scr * .03 + noise(40, 85, 3) * .02, .30 + pat * .45 + noise(12, 86, 4) * .1, 8, .5)

# 9 dry-stone masonry -----------------------------------------------------------
pts = []
for row in range(9):
    n = 7 + (row * 5) % 3; off = rng.random()
    for c in range(n): pts.append([((c + off + rng.uniform(-.17, .17)) / n) % 1, (row + .5 + rng.uniform(-.13, .13)) / 9])
pts = np.array(pts); sc = np.array([1.0, 1.55])
tiled = np.concatenate([pts + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)]) * sc
w2 = (noise(9, 91, 4) * .016, noise(9, 92, 4) * .016)
d, i = cKDTree(tiled).query(np.stack([((u + w2[0]) * sc[0]).ravel(), ((v + w2[1]) * sc[1]).ravel()], -1), k=2)
d, i = d.reshape(S, S, 2), (i % len(pts)).reshape(S, S, 2); gap = d[..., 1] - d[..., 0]
m = smooth(.006, .034, gap); r1 = np.random.default_rng(9).random(len(pts))[i[..., 0]]; r2 = np.random.default_rng(10).random(len(pts))[i[..., 0]]
face = noise(10, 93, 6, .55); tilt = (r1 - .5) * .25
col = ramp(.35 + r1 * .4 + face * .5, [(0, rgb('786c59')), (.5, rgb('b5a78b')), (1, rgb('e4d9c0'))]); col = mix(col, rgb('b88f61'), smooth(.65, .95, r2) * .5)
col = mix(rgb('4d4031') * np.ones((S, S, 3)), col, smooth(.0, .02, gap))
emit('09_masonry', col, m * (.62 + face * .22 + tilt) + smooth(0, .09, gap) * .2, .86 + face * .06, 20, 1.1)

# 10 bark -----------------------------------------------------------------------
base, sl, ro, h, lum = scan('bark_brown_01')
tone = np.clip(.5 + (lum - blur(lum, 50)) * 1.7, 0, 1)
col = ramp(tone, [(0, rgb('2e251c')), (.4, rgb('6a5946')), (.7, rgb('998770')), (1, rgb('c4b59c'))])
emit('10_bark', col, h, .9 + .05 * tone, 5, 1.0, (sl[0] * 1.1, sl[1] * 1.1))

# 11 woven cloth ----------------------------------------------------------------
T = 96; wu, wv = u * T, v * T; over = (np.floor(wu) + np.floor(wv)) % 2
a_ = np.sqrt(np.clip(1 - (2 * (wu % 1) - 1)**2, 0, 1)); b_ = np.sqrt(np.clip(1 - (2 * (wv % 1) - 1)**2, 0, 1))
weave = np.where(over > 0, a_ * (.7 + .3 * b_), b_ * (.7 + .3 * a_)); slub = noise(16, 111, 4, stretch=(1, 8)) + noise(16, 112, 4, stretch=(8, 1))
col = np.ones((S, S, 3)) * (.60 + weave * .22 + slub * .10 + noise(4, 113, 4) * .10)[..., None]
emit('11_cloth', col, weave * .8 + slub * .2, .88 - weave * .05, 5, .5)
sheet = Image.new('RGB', (256 * 6, 256 * 4))
for k, p in enumerate(sorted(OUT.glob('*_a.png'))):
    x, y = k % 6 * 256, k // 6 * 512
    sheet.paste(Image.open(p).convert('RGB').resize((256, 256)), (x, y)); sheet.paste(Image.open(str(p).replace('_a.', '_b.')).convert('RGB').resize((256, 256)), (x, y + 256))
sheet.save(ROOT / '.build/forge/surfaces.jpg', quality=90)
