#!/usr/bin/env python3
"""Forge Nacre's landscape: authored play space + eroded mountain, cliffs, coves.

Outputs (raw, packed into Godot resources by pack.gd):
  .build/forge/height.f32      641x641 float32 metres, 0.5 m grid, row = z
  assets/nacre/terrain_normal.png   2048 macro normals (xz in RG)
  assets/nacre/terrain_splat.png    2048 R path, G sand, B grass, A rock
  assets/nacre/terrain_light.png    2048 R sky visibility, G curvature, B wetness, A flow
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/nacre'
TMP = ROOT / '.build/forge'
OUT.mkdir(parents=True, exist_ok=True); TMP.mkdir(parents=True, exist_ok=True)
N, CELL, X0, Z0 = 641, 0.5, -160.0, -200.0
SEA = -1.4
rng = np.random.default_rng(90317)

xs = X0 + np.arange(N) * CELL
zs = Z0 + np.arange(N) * CELL
X, Z = np.meshgrid(xs, zs)

def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def noise(scale, seed, octaves=5, gain=.5, ridged=False, x=X, z=Z):
    """Gradient noise fbm on an integer lattice; deterministic and vectorised."""
    total = np.zeros_like(x); amp = 1.0; norm = 0.0; f = 1.0 / scale
    for o in range(octaves):
        r = np.random.default_rng(seed * 1009 + o)
        ang = r.random((256, 256)) * 2 * np.pi
        gx, gz = np.cos(ang), np.sin(ang)
        u, v = x * f + 100.3 * o, z * f - 57.7 * o
        iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
        fu, fv = u - iu, v - iv
        su, sv = fu**3 * (fu * (fu * 6 - 15) + 10), fv**3 * (fv * (fv * 6 - 15) + 10)
        def g(a, b):
            ja, jb = (iu + a) & 255, (iv + b) & 255
            return gx[jb, ja] * (fu - a) + gz[jb, ja] * (fv - b)
        n = (g(0, 0) * (1 - su) + g(1, 0) * su) * (1 - sv) + (g(0, 1) * (1 - su) + g(1, 1) * su) * sv
        n *= 1.5
        if ridged: n = 1 - 2 * np.abs(n)
        total += n * amp; norm += amp; amp *= gain; f *= 2.03
    return total / norm

# ---------------------------------------------------------------- play space
PATHS = [
    ([(0, 23), (0, 12), (-1, 2), (1, -9), (-2, -21), (2, -31), (0, -44)], 2.0),
    ([(0, 8), (-9, 4), (-15, 0)], 1.5),
    ([(0, -7), (8, -5), (14, -8)], 1.5),
    ([(-2, -17), (-9, -22)], 1.4),
]
PADS = [  # x, z, radius: level ground under buildings, landmarks and encounters
    (-11, 16, 4.2), (9, 15, 4.4), (17, 8, 4), (-18, 7, 3.6), (-23, 15, 4.2),
    (-5, 10, 2.2), (-15, 0, 3), (14, -8, 3.8), (-9, -22, 2.4), (2, -29, 3.6), (10, 3, 2.2),
    (-2, -32, 1.4), (-10, -3, 3), (10, -12, 3), (-5, -23, 2), (14, -25, 3), (-2, 20, 1.6),
    (7, 5, 1.2), (-18, -12, 1.2), (17, -20, 1.2),
]
def segment_distance(points, x=X, z=Z):
    best = np.full_like(x, 1e9)
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - t * dx, z - az - t * dz))
    return best

def rise(v, a, b, ease=.22):
    """Stair-friendly ramp: linear body with rounded ends, so grade stays walkable."""
    t = np.clip((a - v) / (a - b), 0, 1)
    k = ease
    peak = 1.0 / (1.0 - k)
    lo = peak * t * t / (2 * k)
    mid = peak * (t - k / 2)
    hi = 1 - peak * (1 - t)**2 / (2 * k)
    return np.where(t < k, lo, np.where(t > 1 - k, hi, mid))

def profile(z): return 3.4 * rise(z, -12.5, -25.0) + 4.0 * rise(z, -31.0, -40.2)

path_d = np.minimum.reduce([segment_distance(p) - w for p, w in PATHS])
off_path = smooth(.3, 6.0, path_d)
warp = noise(17, 5, 3) * 4.2 * off_path
play = profile(Z + warp)
undulation = (noise(11, 11, 4) * .55 + noise(27, 12, 2) * .5) * smooth(.2, 5.0, path_d)
free = np.ones_like(X)
for px, pz, r in PADS: free *= smooth(r * .85, r * 1.75, np.hypot(X - px, Z - pz))
free *= smooth(9.8, 14.5, np.hypot(X, Z + 45.0))  # the sanctuary floor
play = profile(Z) * (1 - free) + play * free + undulation * free

ell = np.hypot(X / 27.8, (Z + 13) / 41.5)
theta = np.arctan2(Z + 13, X)                       # +x east, +z south
grad = np.hypot(X / 27.8**2, (Z + 13) / 41.5**2) / np.maximum(ell, 1e-4)
outside = (ell - 1) / np.maximum(grad, 1e-4)        # approx metres beyond the edge

# ------------------------------------------------------------ surrounding land
def bump(cx, cz, rx, rz, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    dx, dz = X - cx, Z - cz
    return np.hypot((dx * c + dz * s) / rx, (-dx * s + dz * c) / rz)

wx, wz = noise(38, 21, 4) * 15, noise(38, 22, 4) * 15
def bumpw(cx, cz, rx, rz, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    dx, dz = X + wx - cx, Z + wz - cz
    return np.hypot((dx * c + dz * s) / rx, (-dx * s + dz * c) / rz)

ridges = noise(74, 31, 7, .46, True)
ridges = .55 * ridges + .45 * noise(52, 33, 5, .5)
fine = noise(19, 32, 5, .5, True)
mountain = np.maximum(0, 1 - bumpw(-92, -118, 88, 78, .5))
mountain = mountain**1.25 * (74 + 38 * ridges)
shoulder = np.maximum(0, 1 - bumpw(-66, -38, 48, 52, -.2))**1.1 * (27 + 11 * ridges)
north = np.maximum(0, 1 - bumpw(10, -118, 66, 40, .1))**1.2 * (36 + 20 * ridges)
upland = np.maximum.reduce([mountain, shoulder, north])
upland += (np.maximum(upland, 0) > 0) * fine * np.minimum(3.2, upland * .12)

shore = 5.5 + noise(15, 41, 4) * 6.5 + 4.5 * np.exp(-((theta - 1.5) / .6)**2)
# a headland carries the lighthouse, a cove bites into the east
shore += 9 * np.exp(-((theta - 2.45) / .30)**2) - 3.2 * np.exp(-((theta - .15) / .28)**2)
cliff = smooth(.7, 3.0, np.where(ell > 1, play, play))
beach = 1 - cliff
drop_steep = play * (1 - smooth(shore - 1.8, shore + 1.7, outside)) + (-7) * smooth(shore - 1.8, shore + 5, outside)
drop_soft = play - (play + 1.3) * smooth(-2.0, shore, outside) - 6.5 * smooth(shore - 1, shore + 22, outside)
coast = drop_steep * cliff + drop_soft * beach
west = smooth(-6, -40, X) * smooth(26, 2, Z)
sea_floor = -7 - 9 * smooth(10, 70, outside)
land = np.maximum(coast, -30)
land = np.where(outside > 24, np.minimum(land, sea_floor), land)
base = np.maximum(land, upland - 7.5)
# connect the play edge to the rising flank without a moat
reach = 1 - smooth(18, 58, outside + noise(26, 43, 4) * 24)
flank = play + np.minimum(np.maximum(0, outside) * .40, 11 + 5 * noise(21, 44, 4)) + np.maximum(0, upland - 8) * .8
link = west * reach
base = np.where(ell > 1, np.maximum(base, flank * link - 14 * (1 - link)), base)

# sea stacks and skerries
stacks = np.full_like(X, -30.0)
for cx, cz, r, h in [(52, -46, 5.5, 17), (60, -57, 3.4, 11), (47, -70, 7.5, 24), (66, -20, 3.2, 7), (44, 24, 3.0, 4.2),
                     (57, 34, 4.5, 6.5), (-45, 38, 4.0, 5.5), (-52, 30, 5.5, 8.5), (28, 50, 2.4, 2.6), (80, -84, 9, 28)]:
    ang = np.arctan2(Z - cz, X - cx)
    d = np.hypot(X - cx + wx * .10, Z - cz + wz * .10) / r
    d = d + .16 * noise(4.5, 51, 4) + .05 * np.sin(ang * 5 + cx)
    head = h * (.80 + .26 * noise(5, 52, 4) + .16 * np.sin(ang + cz))
    body = head * (1 - smooth(.50, 1.12, d)**.8) - 12 * smooth(.95, 1.5, d)
    stacks = np.maximum(stacks, np.where(d < 2.2, body, -30))
base = np.maximum(base, stacks)

# strata: sedimentary ledges bite into steep faces
g0, g1 = np.gradient(base, CELL)
steep = smooth(.55, 1.5, np.hypot(g0, g1))
bed = base + noise(24, 61, 3) * 2.2
ledge = (np.floor(bed / 1.9) + smooth(.25, .8, bed / 1.9 - np.floor(bed / 1.9))) * 1.9
base += (ledge - bed) * smooth(.8, 1.7, np.hypot(g0, g1)) * .55 * smooth(1.0, 1.15, ell)

# -------------------------------------------------- droplet hydraulic erosion
def erode(h, drops, steps=56, seed=3):
    N = h.shape[0]
    r = np.random.default_rng(seed)
    flow = np.zeros_like(h)
    batch = 2500
    floor, ceiling = h - 5.0, h + 1.5
    for b in range(drops // batch):
        px, pz = r.random(batch) * (N - 3) + 1, r.random(batch) * (N - 3) + 1
        start = h[pz.astype(int), px.astype(int)] > SEA + 1.0
        px, pz = px[start], pz[start]
        n = len(px); dx = np.zeros(n); dz = np.zeros(n)
        speed = np.ones(n); water = np.ones(n); sed = np.zeros(n)
        for s in range(steps):
            ix, iz = px.astype(int), pz.astype(int)
            fx, fz = px - ix, pz - iz
            a, bb, c, d = h[iz, ix], h[iz, ix + 1], h[iz + 1, ix], h[iz + 1, ix + 1]
            gx = (bb - a) * (1 - fz) + (d - c) * fz
            gz = (c - a) * (1 - fx) + (d - bb) * fx
            here = a * (1 - fx) * (1 - fz) + bb * fx * (1 - fz) + c * (1 - fx) * fz + d * fx * fz
            dx = dx * .12 - gx * .88; dz = dz * .12 - gz * .88
            ln = np.maximum(np.hypot(dx, dz), 1e-6); dx /= ln; dz /= ln
            nx, nz = np.clip(px + dx, 1, N - 3), np.clip(pz + dz, 1, N - 3)
            jx, jz = nx.astype(int), nz.astype(int); ex, ez = nx - jx, nz - jz
            there = (h[jz, jx] * (1 - ex) + h[jz, jx + 1] * ex) * (1 - ez) + (h[jz + 1, jx] * (1 - ex) + h[jz + 1, jx + 1] * ex) * ez
            dh = there - here
            cap = np.maximum(-dh, .012) * speed * water * 3.6
            deposit = np.where((sed > cap) | (dh > 0), np.where(dh > 0, np.minimum(dh, sed), (sed - cap) * .28), 0)
            take = np.where((sed <= cap) & (dh <= 0), np.minimum((cap - sed) * .22, -dh * .5), 0)
            sed += take - deposit
            delta = deposit - take
            for wgt, oz, ox in (((1 - fx) * (1 - fz), 0, 0), (fx * (1 - fz), 0, 1), ((1 - fx) * fz, 1, 0), (fx * fz, 1, 1)):
                np.add.at(h, (iz + oz, ix + ox), delta * wgt)
            np.add.at(flow, (iz, ix), water)
            np.clip(h, floor, ceiling, out=h)
            speed = np.sqrt(np.maximum(speed**2 - dh * 4.0, .05)); speed = np.minimum(speed, 5)
            water *= .975; px, pz = nx, nz
    return h, flow

# Broad valleys first on a coarse grid, then fine rills; beaches stay smooth.
coarse, broad = erode(base[::4, ::4] / 4.0, 60000, 64, 7)
delta = ndi.zoom(coarse * 4.0 - base[::4, ::4], 641 / 161, order=3)[:N, :N]
height = base + ndi.gaussian_filter(delta, 2.0) * 1.15
half, _ = erode(height[::2, ::2] / 2.0, 70000, 60, 9)
delta = ndi.zoom(half * 2.0 - height[::2, ::2], 641 / 321, order=3)[:N, :N]
height += ndi.gaussian_filter(delta, 1.0) * .9
carved, flow = erode(height.copy(), 60000)
height += (carved - height) * .45
height = height * .5 + ndi.gaussian_filter(height, .9) * .5
height = np.where(stacks > -11, base, height)
height = np.where(base > 0, np.maximum(height, np.minimum(base, 1.2)), height)
height = np.where(base < SEA - .6, np.minimum(height, np.maximum(base, SEA - .9)), height)
soft_shore = smooth(3.5, 1.0, base) * smooth(-12, -4, base)
height = height * (1 - soft_shore) + ndi.gaussian_filter(base, 2.0) * soft_shore

# The authored play surface always wins inside its boundary.
own = smooth(1.12, .985, ell)
# The plateau carries the temple out over the northern cliff.
shelf_n = smooth(13.5, 10.6, np.abs(X)) * smooth(-68.5, -65.5, Z) * smooth(-48, -52, Z)
own = np.maximum(own, shelf_n); play = play * (1 - shelf_n) + 7.4 * shelf_n
height = height * (1 - own) + play * own
# The harbour beach shelves into the bay; the pier stands clear in deeper water.
shelf = smooth(21.0, 33.0, Z + noise(9, 44, 3) * 1.6 + np.abs(X) * .10) * smooth(-24, -15, X) * smooth(30, 20, X)
pier = smooth(9.5, 2.6, np.abs(X)) * smooth(22.0, 29.0, Z)
height = np.where(Z > 14, np.minimum(height, height * (1 - shelf) - 3.1 * shelf - pier * 1.3), height)
edge = np.minimum.reduce([X - X0, -X0 - X, Z - Z0, Z0 + 320 - Z])
height = height * smooth(0, 26, edge) + -16 * (1 - smooth(0, 26, edge))
height = height.astype(np.float32) - .06
height.tofile(TMP / 'height.f32')

# ------------------------------------------------------------- derived maps
R = 2048
coords = np.linspace(0, N - 1, R)
ZZ, XX = np.meshgrid(coords, coords, indexing='ij')
up = ndi.map_coordinates(height, [ZZ, XX], order=3)
wxs, wzs = X0 + XX * CELL, Z0 + ZZ * CELL
cell = 320 / (R - 1)
e2 = np.hypot(wxs / 27.8, (wzs + 13) / 41.5)
rough = smooth(1.02, 1.2, e2)
detail = noise(5.5, 71, 5, .55, True, wxs, wzs) * .42 + noise(1.7, 72, 3, .5, True, wxs, wzs) * .09
gz, gx = np.gradient(up, cell)
slope = np.hypot(gx, gz)
up_d = up + detail * smooth(.35, 1.2, slope) * rough
gz, gx = np.gradient(up_d, cell)
nrm = np.stack([-gx, np.ones_like(gx), -gz], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
Image.fromarray(np.stack([(nrm[..., 0] * .5 + .5) * 255, (nrm[..., 2] * .5 + .5) * 255, np.full((R, R), 128.)], -1).astype(np.uint8)).save(OUT / 'terrain_normal.png')

# sky visibility by horizon marching
h_small = ndi.zoom(up, .5, order=1); vis = np.zeros_like(h_small); cs = 320 / h_small.shape[0]
for k in range(16):
    a = k / 16 * 2 * np.pi; horizon = np.zeros_like(h_small)
    for dist in (1, 2, 3, 5, 8, 13, 21, 34, 55, 89):
        sh = ndi.shift(h_small, (np.sin(a) * dist, np.cos(a) * dist), order=1, mode='nearest')
        horizon = np.maximum(horizon, (sh - h_small) / (dist * cs))
    vis += 1 / np.sqrt(1 + horizon**2) * 0 + (1 - horizon / np.sqrt(1 + horizon**2))
vis = np.clip(ndi.zoom(vis / 16, 2, order=1)[:R, :R], 0, 1)
curve = np.clip(.5 + (up_d - ndi.gaussian_filter(up_d, 5)) * 1.3, 0, 1)
wet = smooth(SEA + 1.05, SEA + .25, up + noise(6, 73, 3, x=wxs, z=wzs) * .3)
fl = np.clip(np.log1p(ndi.map_coordinates(ndi.gaussian_filter(flow, .8), [ZZ, XX], order=1)) / 6, 0, 1)

pd = np.minimum.reduce([segment_distance(p, wxs, wzs) - w for p, w in PATHS])
wob = noise(2.4, 81, 3, x=wxs, z=wzs) * .55
path = smooth(.35, -.35, pd + wob)
trample = np.zeros_like(path)
for px, pz, r in PADS: trample = np.maximum(trample, smooth(r * 1.12, r * .55, np.hypot(wxs - px, wzs - pz) + wob * 1.6))
court = smooth(10.4, 9.2, np.hypot(wxs, wzs + 45) + wob)
path = np.maximum.reduce([path, trample * .40, court * .8])
rock = smooth(.62, 1.05, slope + noise(7, 82, 4, x=wxs, z=wzs) * .28)
rock = np.maximum(rock, smooth(.62, .8, curve) * rough * .7)
altitude = smooth(28, 52, up + noise(20, 83, 4, x=wxs, z=wzs) * 12)
rock = np.maximum(rock, altitude * .75)
sand = smooth(SEA + 1.35, SEA + .7, up + noise(9, 84, 3, x=wxs, z=wzs) * .35) * (1 - rock * .8)
grass = np.clip(1 - path * 1.25 - sand * 1.3 - rock * 1.25, 0, 1)
patch = noise(8.5, 85, 4, x=wxs, z=wzs)
grass *= smooth(-.48, .05, patch) * .75 + .25
grass *= smooth(.05, .9, pd)
splat = np.stack([path, sand, grass, rock], -1)
Image.fromarray((np.clip(splat, 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT / 'terrain_splat.png')
Image.fromarray((np.clip(np.stack([vis, curve, wet, fl], -1), 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT / 'terrain_light.png')

f_ = np.stack([ndi.zoom(np.clip(m, 0, 1), N / R, order=1, grid_mode=False)[:N, :N] for m in (grass, path, rock, sand)], -1)
(f_ * 255).astype(np.uint8).tofile(TMP / 'fields.u8')
def at(x, z): return float(ndi.map_coordinates(height, [[(z - Z0) / CELL], [(x - X0) / CELL]], order=1)[0])
print('peak %.1f  floor %.1f' % (height.max(), height.min()))
inside = ell < 1
gz, gx = np.gradient(height, CELL)
_g = np.hypot(gx, gz) * ((ell < .95) & (Z < 21)); _i = np.unravel_index(_g.argmax(), _g.shape); print('steepest at', xs[_i[1]], zs[_i[0]])
print('max play grade %.1f deg' % np.degrees(np.arctan(np.hypot(gx, gz)[(ell < .95) & (Z < 21)].max())))
for p in [(0, 18), (-15, 0), (14, -8), (-9, -22), (2, -29), (0, -36), (0, -45)]: print(p, round(at(*p), 3))
# preview
L = np.array([-.8, .45, .42]); L /= np.linalg.norm(L)
sh = np.clip((nrm * L).sum(-1), 0, 1) * .8 + .25 * vis
col = np.array([.33, .36, .2]) * splat[..., 2:3] + np.array([.6, .5, .38]) * splat[..., 0:1] + np.array([.8, .72, .55]) * splat[..., 1:2] + np.array([.55, .5, .44]) * splat[..., 3:4]
col = np.clip(col / np.maximum(splat.sum(-1, keepdims=True), .5), 0, 1) * sh[..., None]
col = np.where((up < SEA)[..., None], np.array([.05, .3, .36]) * np.clip(1 + (up - SEA)[..., None] / 14, .2, 1), col)
Image.fromarray((np.clip(col, 0, 1)**(1 / 1.8) * 255).astype(np.uint8)).resize((1024, 1024)).save(TMP / 'terrain_preview.png')
