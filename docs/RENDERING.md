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
| Villagers: bodies, faces, clothes, props | `tools/forge/cast.py`, `villagers.py`; `assets/shaders/villager.gdshader` |
| Villagers' movements | `tools/forge/villagers.gd`, baked into `assets/nacre/villagers/moves_N.res` |
| Gulls, motes, bunting | `scripts/nacre/life.gd` |
| Swords, mantles, armor, Thessa's crown and gown | `tools/forge/regalia.py`, `scripts/nacre/regalia.gd` |
| Faces, hands, skin, eyes, brows | `tools/forge/people.py`, `skin.py`; `assets/shaders/skin.gdshader`, `eye.gdshader` |
| Hairstyles | `tools/forge/grooms.py`, `strands.py`; `assets/shaders/hair.gdshader` |
| Clothing materials and the hero's cape | `tools/forge/outfit.py`, `assets/shaders/outfit.gdshader` |
| Complexions, hair and eye colours, blinking, gaze | `scripts/character_visual.gd` |
| Sword wake | `scripts/nacre/blade_trail.gd`, `assets/shaders/fx_blade.gdshader` |
| The three gifts, sparks and impacts | `scripts/fx.gd`, `fx_surge.gdshader` |
| Attack marks on the ground | `assets/shaders/telegraph.gdshader`, shaped by `content/attacks.gd` |
| Swings, parry, enemy strikes and scene gestures | `tools/forge/moves_data.gd`, baked by `moves.gd` into `assets/characters/moves_N.res` |
| Weather: calm, storm, morning | `scripts/nacre/mood.gd` |
| Thessa's chains | `scripts/nacre/tethers.gd` |
| Flooded harbor and reef | `scripts/nacre/aftermath.gd` |
| Camera work in story scenes | `scripts/story_scene.gd` |

## Rebuilding assets

`tools/forge/build_all.sh` rebuilds everything; name stages to rebuild part of it, for example `tools/forge/build_all.sh surfaces water`. `build_kit.sh ship column_b` and `build_regalia.sh tide_skirt` rebuild single pieces; `build_people.sh` rebuilds both characters; `build_villagers.sh lia dimos` rebuilds single villagers. Hair is grown on the finished head, so heads are always built first. The forge needs Python 3 with numpy, scipy and Pillow, plus Blender 5.3 for sky, rocks, kit, people, regalia and villagers. Playing, testing and exporting need none of that: forged results are committed.

Combat moves are baked by Godot itself: `godot --headless --path . --script res://tools/forge/moves.gd`.

Seeds are fixed. Open the project once afterwards so Godot reimports changed images.

## How it fits together

- **One surface library.** Twelve tileable materials live in two texture arrays. Every hard surface samples the same two arrays, so a new prop costs geometry, not textures. Vertex colour carries baked occlusion (R), edge wear (G), hue variation (B) and height (A).
- **One heightfield.** A 641 × 641 grid at 0.5 m drives the visible ground, collision, planting and sea depth. `Topography.height_at` is the walking surface. After changing the terrain, update landmark heights in `content/island.gd` and run the topography and route checks.
- **Levels of detail.** `Kit.scatter` batches repeated assets and switches between authored LODs by distance.
- **Forged people.** `people.py` subdivides the licensed heads and fingers and adds eyelid rims, eyes with a cornea, brows and lashes. Hair is ribbons of strands. `fit_people.gd` binds the results to the original skeletons, so animations are untouched. The licensed rigs it starts from are in `tools/forge/sources/characters/`.
- **Skin is tinted, not painted.** `skin_N_color.png` holds detail, blood, hair density and oil; `skin_N_detail.png` holds cavity, thinness and the normal. The complexion comes from the swatch, so every tone gets the same detail. Blink travel is stored per vertex in UV2.
- **Stone hair.** `hero_1.scn` carries a hidden `StoneHair` mesh, used only by Thessa's statue.
- **Fused outfits.** Each separately skinned piece costs its own skinning pass per frame. `character_visual.gd` merges pieces that share a material and bind pose at load. Keep new outfit parts on shared materials.
- **Shader warm-up.** On the web, `warmup.gd` compiles every shader variant behind the loading page. Shaders used only by enemies or effects must be added to its `LATER` list, or they will stutter on first use. Each new shader adds roughly half a second or more to a first visit, so reuse existing ones.
- **One sky, several weathers.** Global shader parameters (`storm`, `haze_far`, `haze_sun`, `sea_level`) move sky, sea and land together. `mood.gd` owns the weather and `aftermath.gd` the sea level; nothing is re-baked.
- **Night.** `night` and `star_turn` are global shader parameters: `sky.gdshader` draws stars, the Milky Way and the moon from them, and the ocean dims to match. `mood.gd` picks the hour. `sea_wall.gdshader` is the held wave; three lights behind it throw its color on the quay.
- **Pixel budget.** `main.gd` scales the 3D view down on high-density screens; the interface is not scaled.
- **Lens fade.** Leaves, trunks and stair treads dissolve as they reach the camera. Only `surface_lens.gdshader` pays for `discard`.

## Rules that are easy to break

- Compatibility only: no SSR, SSIL, volumetric fog or `GeometryInstance3D.transparency`.
- Godot already flips back-face normals on two-sided materials. Do not flip them again; foliage turns black.
- Do not feed the packs' roughness maps to a metallic channel. Their blue channel is full, which turned skin into metal in the first 2.0 build.
- Villagers have no skeletons at runtime. Each is one mesh whose vertex shader reads its pose from a baked texture, with three levels of detail. Compatibility delivers only part of the packed custom vertex formats, so bone numbers and weights are packed two to a float. Pose values must be read inside `vertex()` and passed to helper functions.
- Final gift radius equals the ability's real reach. Effects never deal damage.
- The settings switch for environment detail also shortens shadows, from four splits over 78 m to two over 46 m.

## Reviewing

Run `tests/visual_review.tscn` with `-- --shots=dock,village,boss --out=<folder>` to capture fixed viewpoints; add `--clean` to hide the interface. Look at the pictures: a shader that compiles can still be wrong. Then check the browser build, because native captures do not show WebGL behaviour or shader compile time. `?rendercheck=1` on the preview URL logs frame rate.
