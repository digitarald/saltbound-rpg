"""Noise on arbitrary points, usable with or without Blender."""
import numpy as np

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

def smoothstep(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
