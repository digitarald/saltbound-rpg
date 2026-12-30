#!/usr/bin/env python3
"""Tileable ocean detail: spectral ripple normals (RG), height (B), foam (A)."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
ROOT = Path(__file__).resolve().parents[2]
S = 512; r = np.random.default_rng(41)
f = np.fft.fftfreq(S) * S; FX, FY = np.meshgrid(f, f); k = np.hypot(FX, FY); k[0, 0] = 1
direction = np.clip((FX * .86 - FY * .51) / k, -1, 1)
spec = np.exp(-(3.0 / k)**4) * k**-2.35 * (.12 + .88 * direction**2) * np.exp(-(k / 120)**2)
h = np.real(np.fft.ifft2(spec * np.exp(2j * np.pi * r.random((S, S))))); h = (h - h.mean()) / h.std()
sharp = h + .25 * h**2                      # peaked crests, flat troughs
gx = (np.roll(sharp, -1, 1) - np.roll(sharp, 1, 1)); gy = (np.roll(sharp, -1, 0) - np.roll(sharp, 1, 0))
g = .9 / np.percentile(np.hypot(gx, gy), 99)
n = np.stack([-gx * g, -gy * g, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
def fbm(freqs, seed):
    out = np.zeros((S, S)); q = np.random.default_rng(seed)
    for fr, a in freqs:
        s = np.exp(-((k - fr) / (fr * .5))**2); x = np.real(np.fft.ifft2(s * np.exp(2j * np.pi * q.random((S, S))))); out += a * x / x.std()
    return out
web = 1 - np.abs(fbm(((7, 1), (15, .6), (33, .35), (70, .2)), 3)) / 1.6      # lacy filaments
foam = np.clip((web - .35) / .6, 0, 1)**1.6
bubbles = ndi.gaussian_filter(r.random((S, S)), 1, mode='wrap'); bubbles = (bubbles - bubbles.min()) / np.ptp(bubbles)
foam = np.clip(foam * (.55 + bubbles * .8), 0, 1)
hh = np.clip(h / 6 + .5, 0, 1)
Image.fromarray((np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, hh, foam], -1) * 255).astype(np.uint8), 'RGBA').save(ROOT / 'assets/nacre/water_detail.png')
