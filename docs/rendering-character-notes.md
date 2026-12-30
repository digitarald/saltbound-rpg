# Character rendering pass

> Superseded by 2.0, which replaced the skin, hair, eye and clothing materials described here. Also: the short mantle is now a longer cape with a forged shoulder mantle. See [rendering](RENDERING.md).

The authored Quaternius rigs, skeletons, skinning, imported animations and gameplay timing remain unchanged. The existing topology already has smooth character silhouettes; this pass targets material depth and a more expressive outline from the shoulder camera.

## Visible changes

- A short, tailored travelling mantle follows the upper spine. It has 28 by 32 cells on each face, a pinned shoulder line, several fold scales, restrained sea wind and gradually increasing travel lift. The rounded hem, woven bronze edging and wave stitch are original procedural geometry/shading.
- Fabric recolouring preserves painted crease shadows. The previous 0.68 lower bound removed much of the source texture's depth; the new range retains folds while keeping palette selection independent of leather and metal.
- Skin, hair, fabric and eyes now have distinct roughness/specular responses. Skin receives a modest warm backlight, cloth has a restrained grazing sheen, and eyes retain small highlights. Subpixel fabric weave fades with pixel footprint.
- All surfaces, including the new mantle, use the existing per-character ordered opacity fade. Shader instances remain independent between the hero, Ione and creator preview.

The mantle is cosmetic vertex animation attached to the authored skeleton, not a cloth collision simulation. Its short cut and bounded displacement keep it above the legs; extreme poses should still be inspected in the browser. No claim is made that these are replacement high-resolution body scans or newly authored motion capture.

## Verification

Godot headless checks after this change: web behavior 14/14, combat 81/81, animation regression 220/220. A separate temporary mantle probe passed 14 checks across both bodies: presence, spine binding, two tessellated faces, shader mode, camera fade, travel response and bind alignment. Those checks validate structure and gameplay invariants; they do not replace the integrated browser rendering review.

The shader uses Compatibility-supported spatial material outputs. Reference: [Godot spatial shader documentation](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html).
