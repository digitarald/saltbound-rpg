"""Turns the painted Ranger atlas into material zones, plus one tileable page of
fabric relief (leather grain in RG, twill in BA) shared by every garment."""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import meshio
from noise3 import smoothstep
TEX = meshio.ROOT / 'assets/characters/textures'
base = np.asarray(Image.open(TEX / 'T_Ranger_BaseColor.png').convert('RGB').resize((1024, 1024), Image.LANCZOS), np.float32) / 255; orm = np.asarray(Image.open(TEX / 'T_Ranger_ORM.png').convert('RGB').resize((1024, 1024), Image.LANCZOS), np.float32) / 255
lum = base @ [.3, .6, .1]; green = smoothstep(1.02, 1.25, base[..., 1] / np.maximum(base[..., 0], .01)) * (orm[..., 2] < .4); dark = smoothstep(.205, .175, ndi.gaussian_filter(lum * green, 5) / np.maximum(ndi.gaussian_filter(green, 5), .05)) * green
wool = green * (1 - dark)
# local contrast only: seams, stitches and folds survive, painted gradients do not
w = np.maximum(ndi.gaussian_filter(np.ones_like(lum), 1), .01); broad = ndi.gaussian_filter(lum, 22); relief = np.clip(.5 + .5 * np.clip((lum - broad) / np.maximum(broad, .04), -1, 1) * .9, 0, 1); fold = np.clip(.5 + (ndi.gaussian_filter(lum, 3) - broad) * 2.2, 0, 1)
Image.fromarray((np.stack([wool, dark, relief, np.clip(orm[..., 2], 0, 1)], 2).clip(0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(TEX / 'outfit_zones.png', optimize=True)
N = 512; rng = np.random.default_rng(8); y, x = np.mgrid[0:N, 0:N].astype(np.float32); g = lambda s: ndi.gaussian_filter(rng.normal(size=(N, N)), s, mode='wrap'); n = lambda a: a / a.std()
pts = rng.random((1500, 2)) * N; from scipy.spatial import cKDTree
d, _ = cKDTree(pts, boxsize=N).query(np.stack([(x + n(g(7)) * 1.6) % N, (y + n(g(7)) * 1.6) % N], 2).reshape(-1, 2), k=2); cell = smoothstep(0, 5.5, d[:, 1] - d[:, 0]).reshape(N, N); leather = cell * .9 + n(g(9)) * .22 + n(g(1.2)) * .06 - np.clip(n(g(3)) - 2.0, 0, 1) * .5
jit = n(g(5)) * .35; a = (x + jit) * 2 * np.pi * 64 / N; b = (y + jit) * 2 * np.pi * 64 / N; over = np.sin((a + b) / 2) > 0; twill = np.abs(np.sin(a * .5 + np.pi / 4 * (np.floor((y / N * 64)) % 4))) ** .6 * .7 + np.abs(np.sin(b)) ** .7 * .35 + n(g(1)) * .10 + n(g(14)) * .16
def normal(h, k): h = ndi.gaussian_filter(h, .6, mode='wrap'); return np.stack([-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k], 2)
Image.fromarray(((np.concatenate([normal(leather, .9), normal(twill, .55)], 2) * .5 + .5).clip(0, 1) * 255).astype(np.uint8), 'RGBA').save(TEX / 'fabric_relief.png', optimize=True)
print('PAINTED outfit')
