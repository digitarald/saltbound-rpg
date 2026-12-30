"""Blender: physical late-afternoon sky with volumetric cumulus -> HDR panorama.
   blender -b --factory-startup -P tools/forge/sky.py -- [width] [samples]
"""
import bpy, math, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
W = int(args[0]) if args else 3072
SPP = int(args[1]) if len(args) > 1 else 48
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'METAL'; prefs.get_devices()
for d in prefs.devices: d.use = True
sc.cycles.device = 'GPU'; sc.cycles.samples = SPP; sc.cycles.use_denoising = True
sc.cycles.volume_max_steps = 256
for a, v in (('volume_step_rate', 1.0), ('volume_bounces', 12), ('max_bounces', 14)):
    if hasattr(sc.cycles, a): setattr(sc.cycles, a, v)
# Godot (x, y, z) == Blender (x, -z, y). Sun vector in Godot: (-.80, .45, .42)
sx, sy, sz = -.80, -.42, .45
elev = math.asin(sz / math.sqrt(sx*sx + sy*sy + sz*sz)); az = math.atan2(sx, sy)
world = bpy.data.worlds.new('Sky'); sc.world = world; world.use_nodes = True
nt = world.node_tree; bg = nt.nodes.get('Background') or nt.nodes.new('ShaderNodeBackground')
out = nt.nodes.get('World Output') or nt.nodes.new('ShaderNodeOutputWorld')
sky = nt.nodes.new('ShaderNodeTexSky')
kinds = [i.identifier for i in sky.bl_rna.properties['sky_type'].enum_items]; print('sky types', kinds)
for k in ('MULTIPLE_SCATTERING', 'NISHITA'):
    if k in kinds: sky.sky_type = k; break
sky.sun_disc = False; sky.sun_elevation = elev; sky.sun_rotation = az
for a, v in (('air_density', 1.1), ('dust_density', 1.6), ('aerosol_density', 1.6), ('ozone_density', 1.6), ('altitude', 10)):
    if hasattr(sky, a): setattr(sky, a, v)
bg.inputs['Strength'].default_value = .16
nt.links.new(sky.outputs[0], bg.inputs['Color']); nt.links.new(bg.outputs[0], out.inputs['Surface'])
sun = bpy.data.lights.new('Sun', 'SUN'); sun.energy = 13.0; sun.color = (1, .80, .56); sun.angle = .01
so = bpy.data.objects.new('Sun', sun); sc.collection.objects.link(so)
from mathutils import Vector
so.rotation_euler = Vector((sx, sy, sz)).to_track_quat('Z', 'Y').to_euler()

def cloud(name, size, z, thick, scale, cover, density, seed, stretch=(1, 1, 1)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, z + thick / 2)); o = bpy.context.object
    o.name = name; o.scale = (size, size, thick)
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    N, L = t.nodes.new, t.links.new
    geo = N('ShaderNodeNewGeometry'); mp = N('ShaderNodeMapping'); mp.inputs['Scale'].default_value = stretch
    mp.inputs['Location'].default_value = (seed * 13.7, seed * 7.1, 0); L(geo.outputs['Position'], mp.inputs[0])
    n1 = N('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = scale; n1.inputs['Detail'].default_value = 3
    n2 = N('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = scale * 5.2; n2.inputs['Detail'].default_value = 7; n2.inputs['Roughness'].default_value = .62
    L(mp.outputs[0], n1.inputs['Vector']); L(mp.outputs[0], n2.inputs['Vector'])
    sep = N('ShaderNodeSeparateXYZ'); L(geo.outputs['Position'], sep.inputs[0])
    def math_(op, a, b=None, clamp=False):
        q = N('ShaderNodeMath'); q.operation = op; q.use_clamp = clamp
        for k, val in enumerate((a, b)):
            if val is None: continue
            if isinstance(val, (int, float)): q.inputs[k].default_value = val
            else: L(val, q.inputs[k])
        return q.outputs[0]
    h = math_('DIVIDE', math_('SUBTRACT', sep.outputs['Z'], z), thick, True)
    # flat bases, billowing tops: coverage threshold climbs with height
    base = math_('SUBTRACT', n1.outputs[0], cover)
    grow = math_('SUBTRACT', base, math_('MULTIPLY', math_('POWER', h, 1.4), .15))
    eroded = math_('SUBTRACT', grow, math_('MULTIPLY', math_('SUBTRACT', 1.0, n2.outputs[0]), .13))
    dens = math_('MULTIPLY', eroded, density * 14, False)
    soft = math_('MULTIPLY', math_('MINIMUM', math_('MAXIMUM', dens, 0.0), density), math_('MULTIPLY', h, 9.0, True))
    v = N('ShaderNodeVolumeScatter'); v.inputs['Color'].default_value = (.97, .975, .985, 1); v.inputs['Anisotropy'].default_value = .45
    L(soft, v.inputs['Density']); mo = N('ShaderNodeOutputMaterial'); L(v.outputs[0], mo.inputs['Volume'])
    o.data.materials.append(m)
cloud('Cumulus', 260, 12, 15, .043, .522, .62, 5)
cloud('Cirrus', 420, 42, 3, .030, .52, .10, 9, (.35, 1.5, 1))
bpy.ops.mesh.primitive_plane_add(size=1200, location=(0, 0, -4)); g = bpy.context.object
gm = bpy.data.materials.new('Bounce'); gm.use_nodes = True; e = gm.node_tree.nodes.new('ShaderNodeEmission')
e.inputs[0].default_value = (.50, .58, .70, 1); e.inputs[1].default_value = 1.5
gm.node_tree.links.new(e.outputs[0], [n for n in gm.node_tree.nodes if n.type == 'OUTPUT_MATERIAL'][0].inputs['Surface'])
g.data.materials.append(gm); g.visible_camera = False
cam = bpy.data.cameras.new('Pano'); cam.type = 'PANO'
if hasattr(cam, 'panorama_type'): cam.panorama_type = 'EQUIRECTANGULAR'
else: cam.cycles.panorama_type = 'EQUIRECTANGULAR'
cam.clip_end = 2000
co = bpy.data.objects.new('Pano', cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0, 0, .2); co.rotation_euler = (math.pi / 2, 0, 0)      # image centre = Blender +Y = Godot -Z
sc.render.resolution_x = W; sc.render.resolution_y = W // 2; sc.render.resolution_percentage = 100
sc.render.use_border = True; sc.render.border_min_x = 0; sc.render.border_max_x = 1; sc.render.border_min_y = .49; sc.render.border_max_y = 1
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_mode = 'RGB'; sc.render.image_settings.color_depth = '16'
sc.view_settings.view_transform = 'Raw' if 'Raw' in [i.name for i in type(sc.view_settings).bl_rna.properties['view_transform'].enum_items] else sc.view_settings.view_transform
sc.render.filepath = str(ROOT / '.build/forge/sky.exr'); bpy.ops.render.render(write_still=True)
sc.render.image_settings.file_format = 'JPEG'
try: sc.view_settings.view_transform = 'AgX'
except Exception: pass
bpy.data.images['Render Result'].save_render(str(ROOT / '.build/forge/sky_preview.jpg'))
