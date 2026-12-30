# Rendering · 2.0

Nacre is built from forged assets. Offline scripts in `tools/forge/` sculpt the landscape, grow the plants, model the buildings and render the sky; the game loads the results from `assets/nacre/` and draws them with a small set of shared shaders. The renderer is still Godot 4.7.2 Compatibility (WebGL 2), so the game keeps running from a link.

## Editing map

| Change | Start here |
| --- | --- |
| What stands where: harbor, village, road, ruins, sanctuary, colliders, markers | `scripts/world.gd` |
| Heights and walkable ground | `tools/forge/terrain.py`, read through `content/topography.gd` |
| Ground, stone, plaster, timber and bronze materials | `tools/forge/surfaces.py`, `scripts/nacre/kit.gd` (`SURFACES`), `assets/shaders/surface.gdshader`, `terrain.gdshader` |
| Houses, temple, columns, pier, ship, props | `tools/forge/architecture.py` |
| Trees, shrubs, flowers, grass | `tools/forge/flora.py`, `foliage_atlas.py`; planted by `scripts/nacre/flora.gd` |
| Cliffs and boulders | `tools/forge/rocks.py`; placed by `scripts/nacre/geology.gd` |
| Sky, sun, haze, shadows, glow | `tools/forge/sky.py`, `scripts/nacre/atmosphere.gd` |
| Sea and shoreline | `scripts/nacre/ocean.gd`, `assets/shaders/ocean.gdshader` |
| Gulls, motes, bunting | `scripts/nacre/life.gd` |
| Swords, mantles, armor, Thessa's crown and gown | `tools/forge/regalia.py`, `scripts/nacre/regalia.gd` |
| Skin, dyed cloth and the hero's cape | `scripts/character_visual.gd`, `assets/characters/character_dye.gdshader` |
| Sword wake and the three gifts | `scripts/fx.gd`, `assets/shaders/fx_blade.gdshader`, `fx_surge.gdshader` |

## Rebuilding assets

`tools/forge/build_all.sh` rebuilds everything; name stages to rebuild part of it, for example `tools/forge/build_all.sh surfaces water`. `build_kit.sh ship column_b` and `build_regalia.sh tide_skirt` rebuild single pieces. The forge needs Python 3 with numpy, scipy and Pillow, plus Blender 5.3 for sky, rocks, kit and regalia. Playing, testing and exporting need none of that: forged results are committed.

Seeds are fixed. Open the project once afterwards so Godot reimports changed images.

## How it fits together

- **One surface library.** Twelve tileable materials live in two texture arrays. Every hard surface samples the same two arrays, so a new prop costs geometry, not textures. Vertex colour carries baked occlusion (R), edge wear (G), hue variation (B) and height (A).
- **One heightfield.** A 641 × 641 grid at 0.5 m drives the visible ground, collision, planting and sea depth. `Topography.height_at` is the walking surface. After changing the terrain, update landmark heights in `content/island.gd` and run the topography and route checks.
- **Levels of detail.** `Kit.scatter` batches repeated assets and switches between authored LODs by distance.
- **Fused outfits.** Each separately skinned piece costs its own skinning pass per frame. `character_visual.gd` merges pieces that share a material and bind pose at load. Keep new outfit parts on shared materials.
- **Shader warm-up.** On the web, `warmup.gd` compiles every shader variant behind the loading page. Shaders used only by enemies or effects must be added to its `LATER` list, or they will stutter on first use. Each new shader adds roughly half a second or more to a first visit, so reuse existing ones.
- **Pixel budget.** `main.gd` scales the 3D view down on high-density screens; the interface is not scaled.
- **Lens fade.** Leaves, trunks and stair treads dissolve as they reach the camera. Only `surface_lens.gdshader` pays for `discard`.

## Rules that are easy to break

- Compatibility only: no SSR, SSIL, volumetric fog or `GeometryInstance3D.transparency`.
- Godot already flips back-face normals on two-sided materials. Do not flip them again; foliage turns black.
- Final gift radius equals the ability's real reach. Effects never deal damage.
- The settings switch for environment detail also shortens shadows, from four splits over 78 m to two over 46 m.

## Reviewing

Run `tests/visual_review.tscn` with `-- --shots=dock,village,boss --out=<folder>` to capture fixed viewpoints; add `--clean` to hide the interface. Look at the pictures: a shader that compiles can still be wrong. Then check the browser build, because native captures do not show WebGL behaviour or shader compile time. `?rendercheck=1` on the preview URL logs frame rate.
