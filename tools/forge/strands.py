"""Paints the strand atlas for hair cards: eight locks, root at the top.
R strand light, G strand identity, B depth within the lock, A coverage."""
import numpy as np
from PIL import Image, ImageDraw
import meshio
S, UP = 1024, 3
rng = np.random.default_rng(12)
def lock(count, spread, gather, tip, wild, thick):
    w, h = S // 8 * UP, S * UP; layers = [Image.new('L', (w, h), 0) for _ in range(4)]; draws = [ImageDraw.Draw(q) for q in layers]; t = np.linspace(0, 1, 40)
    for k in range(count):
        depth = k / max(count - 1, 1); x0 = .5 + rng.uniform(-1, 1) * spread * .5; aim = .5 + (x0 - .5) * (1 - gather) + rng.normal() * .03; end = tip + (1 - tip) * rng.random()**.8 * (1 - .5 * abs(x0 - .5) * 2)
        s = t * end; ease = s**1.6; x = x0 + (aim - x0) * ease + np.sin(s * rng.uniform(2, 5) + rng.uniform(0, 6.3)) * wild * s; x = np.clip(x, .02, .98); light = .52 + .40 * depth + rng.normal() * .07; ident = rng.random(); wide = thick * UP * rng.uniform(.7, 1.25)
        for j in range(39):
            q = wide * (1 - .75 * (j / 39)**3); a = (x[j] * w, s[j] * h); b = (x[j + 1] * w, s[j + 1] * h); poly = [(a[0] - q / 2, a[1]), (a[0] + q / 2, a[1]), (b[0] + q / 2, b[1] + 1), (b[0] - q / 2, b[1] + 1)]
            for d, v in zip(draws, (light, ident, .25 + .75 * depth, 1.)): d.polygon(poly, fill=int(np.clip(v, 0, 1) * 255))
    return [np.asarray(q.resize((S // 8, S), Image.LANCZOS), np.float32) for q in layers]
#        count spread gather tip  wild  thick
LOCKS = [(150, .92, .30, .80, .020, 2.1), (130, .90, .45, .74, .028, 2.0), (120, .86, .62, .70, .030, 2.0), (84, .92, .35, .62, .040, 1.7), (52, .92, .25, .55, .055, 1.5), (22, .90, .10, .50, .080, 1.3), (4, .55, .55, .80, .010, 4.2), (30, .88, .55, .45, .035, 2.6)]
page = np.zeros((S, S, 4), np.float32)
for i, a in enumerate(LOCKS):
    r, g, b, c = lock(*a); m = np.maximum(c / 255, .02); page[:, i * S // 8:(i + 1) * S // 8] = np.stack([np.clip(r / m, 0, 255), np.clip(g / m, 0, 255), np.clip(b / m, 0, 255), c], 2)
# bleed colour outward so filtering never drags in black
from scipy.ndimage import distance_transform_edt
far = distance_transform_edt(page[..., 3] < 60, return_distances=False, return_indices=True); page[..., :3] = page[far[0], far[1], :3]
Image.fromarray((page + .5).clip(0, 255).astype(np.uint8), 'RGBA').save(meshio.ROOT / 'assets/characters/textures/hair_strands.png', optimize=True)
print('PAINTED strands')
