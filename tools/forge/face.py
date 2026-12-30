"""The licensed sculpt, its landmarks and its hairline."""
import json
import numpy as np
import meshio
from noise3 import gnoise, smoothstep
PEOPLE = meshio.ROOT / '.build/forge/people'; TEX = meshio.ROOT / 'assets/characters/textures'

def load(body):
    head = json.loads((PEOPLE / f'body_{body}.json').read_text()); blob = (PEOPLE / f'body_{body}.bin').read_bytes(); out = {}
    for p in head['parts']:
        n, o, s = p['count'], p['at'], p['span']; d = dict(p)
        for k, c, t in (('pos', 3, '<f4'), ('nrm', 3, '<f4'), ('uv', 2, '<f4'), ('bones', s, '<i4'), ('weights', s, '<f4')):
            d[k] = np.frombuffer(blob, t, n * c, o).reshape(n, c); o += n * c * 4
        d['idx'] = np.frombuffer(blob, '<i4', p['indices'], o).reshape(-1, 3); out[p['name'] + (f"_{p['surface']}" if p['surface'] else '')] = d
    return head['bones'], out

class Face:
    """Landmarks measured from the sculpt itself."""
    def __init__(s, body, parts):
        e = parts['Eyes']['pos']; e = e[e[:, 0] > 0]; lo, hi = e.min(0), e.max(0)
        s.eye = (lo + hi) / 2; s.er = float((hi - lo)[:2].mean() / 2)
        f = parts['FaceAndNeck']; p = f['pos'][np.unique(f['idx'])]; mid = p[np.abs(p[:, 0]) < .002]
        s.nose = mid[np.argmax(mid[:, 2])]; s.top = p[:, 1].max(); s.chin = s.nose[1] - (.070 if body == 0 else .069)
        s.lip = 1.6240 if body == 0 else 1.5828; s.lift = s.eye[1] - 1.6985
        s.body = body; s.skull = np.array([0, 1.715 + s.lift, -.008])

def blob(p, c, r): return np.exp(-(((p - c) / r)**2).sum(1))
def mirror(p): return np.c_[np.abs(p[:, 0]), p[:, 1:]]

HAIRLINE = np.array([[0, 1.772], [22, 1.772], [38, 1.762], [50, 1.742], [60, 1.733], [68, 1.700], [76, 1.684], [84, 1.690], [91, 1.716], [108, 1.712], [122, 1.662], [140, 1.618], [180, 1.604]])
def azimuth(p, F): return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - F.skull[2]))
def scalp(p, F, soft=.006, seed=5):
    line = np.interp(azimuth(p, F), HAIRLINE[:, 0], HAIRLINE[:, 1]) + F.lift
    d = p[:, 1] - line + gnoise(p, .012, seed, 3) * .006
    return smoothstep(-soft, soft, d)

