"""Sculpt fractured limestone: planar cleavage, bedding ledges, weathering."""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bl import *
start()
def rock(name, seed, size, cuts, strata, rough, tris, flat=0., levels=(1, .28, .07)):
    rng = np.random.default_rng(seed); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=6, radius=1); o = bpy.context.object; me = o.data; n = len(me.vertices); v = np.empty(n * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3)
    v = np.sign(v) * np.abs(v)**.72; v = v * (1 + .20 * gnoise(v + seed, .9, seed, 3))[:, None]
    for k in range(cuts):                                  # cleavage planes, mostly along bedding and joints
        d = rng.normal(size=3); d[2] *= .55 if k % 3 else 2.2; d = unit(d); lim = rng.uniform(.52, .92); over = np.maximum(v @ d - lim, 0); v -= d * (over * rng.uniform(.86, 1.0))[:, None]
    v *= np.array(size) / 2
    z = v[:, 2] + gnoise(v, 1.6, seed + 5, 2) * .25; bed = strata * (.9 + .5 * gnoise(np.stack([z * 0, z * 0, z], -1), .8, seed + 6, 2)); t = z / np.maximum(bed, .05); ledge = np.abs((t % 1) - .5) * 2
    out = unit(v * [1, 1, .15]); v += out * ((smooth_(ledge) - .5) * strata * .42)[:, None]
    crack = np.clip((gnoise(v, .9, seed + 7, 3, .5, True) - .80) / .2, 0, 1); nrm = unit(v / np.array(size)); v -= nrm * (crack * .10 * rough)[:, None]
    v += nrm * ((gnoise(v, .55, seed + 8, 5, .55) * .13 + gnoise(v, .12, seed + 9, 3) * .022) * rough)[:, None]
    if flat: v[:, 2] = np.where(v[:, 2] < -size[2] * flat, -size[2] * flat, v[:, 2])
    v[:, 2] -= v[:, 2].min(); me.vertices.foreach_set('co', v.ravel()); me.update(); mat = bpy.data.materials.get('rock') or bpy.data.materials.new('rock'); me.materials.append(mat); full = len(me.polygons)
    for i, l in enumerate(levels): c = decimate(o, tris * l / full); export(c, '%s_lod%d' % (name, i), 'rocks', ao_dist=max(size) * .45, rays=24, smooth=62, splash=False); bpy.data.objects.remove(c)
    bpy.data.objects.remove(o)
def smooth_(x): return x * x * (3 - 2 * x)
ALL = {
 'boulder_a': (3, (2.2, 1.9, 1.5), 13, .30, 1.0, 1900, .32), 'boulder_b': (8, (1.7, 2.4, 1.2), 15, .22, .9, 1700, .30), 'boulder_c': (14, (1.5, 1.4, 1.7), 17, .34, .8, 1700, .34), 'slab': (21, (3.4, 2.4, .9), 14, .20, .9, 1900, .25),
 'cliff_a': (31, (7.5, 4.4, 8.5), 20, .75, 2.4, 4200, 0.), 'cliff_b': (37, (10.5, 4.8, 6.5), 22, .62, 2.4, 4400, 0.), 'cliff_c': (44, (5.2, 4.2, 10.5), 20, .85, 2.4, 3800, 0.), 'stone': (51, (.62, .5, .36), 11, .12, .28, 420, .3)}
pick = sys.argv[sys.argv.index('--') + 1:] or list(ALL)
for n in pick: s = ALL[n]; rock(n, s[0], s[1], s[2], s[3], s[4], s[5], s[6])
