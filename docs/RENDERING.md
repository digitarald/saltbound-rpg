# Coastal rendering · 1.5

The visual direction is a sunlit mythic Mediterranean coast: warm limewash and worn clay, teal water, silvery olive leaves, dark cypresses, lavender and weathered bronze. Large forms, material response and lighting belong together. More polygons alone do not make a coherent scene.

## Editing map

| File | Visual responsibility |
| --- | --- |
| `scripts/world.gd` | Landmark placement, walking surfaces, colliders, interaction markers and orchestration |
| `scripts/coastal_architecture.gd` | Rounded houses, curved roof tiles, arched joinery, pottery, climbing plants and harbor craft |
| `scripts/coastal_village.gd` | Courtyards, market pergola, laundry spans and the northward gateway |
| `content/topography.gd`, `scripts/island_terrain.gd` | Shared height profile, ground mesh/collision and ramp-following path strips |
| `scripts/sanctuary_pediment.gd` | Deep stone pediment, rolled mouldings, dentils and bronze tide/solar relief |
| `scripts/coastal_ground.gd` | Continuous eroded coast, beveled paving and carved column flutes |
| `scripts/verdant.gd` | Individual leaf sprays, curved grass and clustered meadow flowers |
| `scripts/coastal_lighting.gd` | Sun/sky alignment, ambient fill, haze, contact shading and distant islands |
| `assets/world_ground.gdshader` | Photographic earth detail, irregular soil/grass/mineral transitions |
| `assets/world_limestone.gdshader` | Stone veins, crevices, lichen, roughness and dampness |
| `assets/water.gdshader`, `assets/world_foam.gdshader` | Irregular wave fields, shallow-water color and shoreline foam |
| `scripts/character_visual.gd` | Spine-attached travel mantle and material assignment |
| `assets/characters/character_dye.gdshader` | Skin, hair, fabric, leather/metal preservation, cloth motion and camera fading |

The new geometry is original procedural work. Existing Quaternius rigs/clips, Poly Haven texture sources and their notices remain unchanged. Static architectural parts are assembled by material without removing their geometry. This keeps editing in small named builders while preserving the visible detail.

## Quality baseline

The editor and browser both use Godot 4.7.2 Compatibility, with 4× MSAA and 4096 directional shadows. Dense vegetation is the default for new settings; existing preferences remain valid. Both density options use the same curved grass and leaf geometry. Neither replaces trees with opaque canopy balls.

Compatibility supports simplified SSAO in this engine version: use Radius and Intensity. It also has its own glow implementation. These are enabled for contact depth and restrained bright highlights. SSR, SSIL and volumetric fog remain outside this renderer. See [Godot's environment documentation](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html).

The distant islands use authored blue/lavender atmospheric colors. They deliberately do not receive a second round of directional lighting and fog, which made them look like white snow-covered mountains during the first browser review. Their topology shares vertices for smooth normal generation.

Grass, leaf sprays and flowers retain the path, building, encounter and landing exclusions, with a new market footprint exclusion. Tree colliders and building footprints remain unchanged. Six additional village collision bodies sit outside the protected main route. Paving follows the ramps within three centimetres of the sampled surface; backing strips follow it within three millimetres. Visible cliffs are a continuous eroded mesh around the existing shoreline.

## Level composition

The harbor opens into two garden courtyards and a covered market. Laundry and canopy cloth connect the houses at human scale. A stone gateway frames the road north. The Moonwell occupies a 1.1 m terrace; the route then climbs to the 3.9 m sanctuary plateau. Maximum ramp grade is approximately 28 degrees. Both terrain rendering and collision come from the same sampled mesh, while road stones align with the local surface normal.

Topography returns an elevation offset; the floor base remains -0.06 m. Landmark/checkpoint heights in `content/island.gd` follow that profile. The director raises buried old save positions onto the terrain while preserving x/z, resources, identity and version-1 schema. Valid elevated saves retain their heights; the save validator accepts the new elevation range. Update the topography, landmark values and route checks together when changing the level.

## Character cloth

The new short travel mantle follows the authored upper spine. Its neckline stays pinned; the hem has bounded wind and movement deformation. It is cosmetic secondary motion, not collision-based cloth simulation. Both body types use the same material/fade contract, with adjusted widths. Dye shading retains painted creases instead of clamping them into a flat patch of color.

## Review discipline

Build with `python3 tools/web.py build`, refresh the browser, and inspect the actual play camera as well as the title overview. Check close and distant foliage, sunlit and shaded stone, water at grazing angles, both body types, the cloak during movement, and interaction readability. A shader that parses headlessly can still look wrong on screen.

For a diagnostic run, add `?rendercheck=1` to the preview URL. This enables Godot's own FPS logging in the browser console without changing game settings or rendering quality. The ordinary URL remains quiet. Measure actual movement after shader startup; do not treat a background tab or a single screenshot as a frame-rate result.

The first integrated review caught a cypress placement bug: two golden-ratio sequences were correlated, collapsing foliage into a helix. Height and azimuth now use independent deterministic draws, with height-band/angular-sector coverage checked before the second browser review. The ocean's regular crossed sine pattern was also replaced by independently moving directional noise bands.

See `WEB_VERIFICATION.md` for the actual checks and remaining platform coverage. Quality decisions should follow rendered evidence; there is no speculative low-end polygon budget for this pass.
