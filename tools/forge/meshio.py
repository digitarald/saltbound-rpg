"""Neutral mesh container shared by numpy and Blender forges; packed by pack.gd."""
import json
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / '.build/forge/meshes'

def write(name, surfaces, folder='flora'):
    """surfaces: dicts with mat, pos, nrm, uv, col (0..1 rgba), idx. Godot axes, clockwise faces."""
    DIR.mkdir(parents=True, exist_ok=True); head = {'folder': folder, 'surfaces': []}; blob = b''
    for s in surfaces:
        n = len(s['pos'])
        if n == 0: continue
        parts = {'pos': (s['pos'], '<f4'), 'nrm': (s['nrm'], '<f4'), 'uv': (s.get('uv', np.zeros((n, 2))), '<f4'),
                 'col': (np.clip(np.asarray(s.get('col', np.ones((n, 4)))) * 255, 0, 255), 'u1'), 'idx': (s['idx'], '<i4')}
        meta = {'mat': s['mat'], 'count': n}
        for k, (v, t) in parts.items():
            d = np.ascontiguousarray(v, dtype=t).tobytes(); meta[k] = [len(blob), len(d)]; blob += d
        head['surfaces'].append(meta)
    (DIR / (name + '.json')).write_text(json.dumps(head)); (DIR / (name + '.bin')).write_bytes(blob)
    return sum(len(s['idx']) for s in surfaces) // 3
