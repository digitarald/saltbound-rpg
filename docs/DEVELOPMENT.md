# Extend Saltbound

Run `python3 tools/web.py dev`. For fast iteration, import `project.godot` in Godot and run `scenes/main.tscn`. Both previews use Compatibility. Re-export and refresh the browser to validate shipping behavior.

## Add or move an encounter

Edit `content/island.gd`. Each `ENCOUNTERS` record has a stable save ID, a kind understood by `Enemy.configure`, and a position:

```gdscript
{"id":"wraith_marsh_east","kind":"wraith","position":Vector3(18,0,-15)}
```

The director creates it when the investigation begins, connects defeat, and records that ID in save flags. Use a new ID for new content. Moving an encounter preserves its state; renaming its ID makes old saves treat it as new. Adding one changes difficulty and route expectations: update those checks deliberately and play the approach. Avoid blocking roads and interaction points.

`POINTS` defines interaction/marker locations, not every decorative mesh. Landmarks are hand-composed in `world.gd`; move their geometry too when relocating a clue. `ARRIVAL`, `MOONWELL_CHECKPOINT`, `HUNT_CHECKPOINT` and `GUARDIAN` keep repeated spawn coordinates together. This remains one authored island, not a general level editor.

## Add dialogue or a consequence

`content/story.gd` returns speaker/body/choices dictionaries. `_choice(id, label, detail)` supplies a stable action ID. Add its consequence to `main.gd`'s `_on_choice`: set a boolean flag, update a checkpoint, or open the next dialogue. Presentation belongs in `interface.gd`; save-affecting behavior belongs in the director.

Update the objective when a new quest stage needs guidance. Keep consequences readable before committing them. Adding lore requires an interaction point/prop and an interaction branch, not only journal prose. Gift names and explanations already come from `Story.AFFINITIES`.

## Change controls or balance

Bindings live in `content/controls.gd`. Add the action there, consume it in its actor/director, and update UI hints and the player guide. `install()` is idempotent because fixtures and scene reloads invoke it repeatedly.

Movement/resource constants are near the top of `hero.gd`. `action_timing.gd` shares action timing; change contact and animation together. Enemy setup/phases live in `enemy.gd`. Keep hit logic out of effects and shaders. Run controller and animation checks when changing an action window.

## Change characters, textures or scenery

The two runtime rigs, textures, licenses and provenance are under `assets/characters/`. Appearance palettes live in `character_visual.gd`. The adapter expects the prepared rig and clip metadata, not an arbitrary downloaded model. `tools/assets/inspect_characters.gd` inspects glTF; `prepare_characters.gd` accepts JSON describing obtained source paths, material roles and exact clip mappings. The original vendor archives are not bundled. See [character provenance](../assets/characters/README.md).

`bronze_sword.scn` is the extracted original sword used by preparation. Replace it and rebuild both hero bundles to change the sword. Routine edits need no asset rebuild. Preserve resource UIDs when moving files. Edit texture import choices in source-adjacent `.import` files, not generated `.godot/` data.

Scenery placement is assembled in named `_build_*` sections of `world.gd`; focused coastal builders own houses, courtyards, stonework, foliage and lighting. See the [rendering map](RENDERING.md) before editing. Add grass exclusions around solid props and review from the shoulder camera with dense vegetation both on and off.

`content/topography.gd` is the shared elevation profile. It returns an offset above the -0.06 m base; `island_terrain.gd` generates both the visible ground and its collision mesh. Update authored landmark/checkpoint heights in `content/island.gd` when changing the terrain. World-level mesh helpers add terrain height; module-local meshes use their parent placement. Do not apply both. Road stones align to the local normal, and path backing samples the same surface. Test old saves after changing elevations.

Village walls are real obstacles. Update walked-route waypoints when a new garden or gateway changes the natural approach, and verify that the player can still reach every clue. Keep stable encounter IDs and interaction IDs even when changing the scenery.

## Browser boundary

`web/shell.html` is plain HTML/CSS/JavaScript using Godot export placeholders. Edit it instead of generated `.build/web/index.html`. It launches on a click, handles loading/errors and exposes fullscreen. No framework, bundler or server API is involved.

`browser_session.gd` listens for pointer-lock loss so browser Escape pauses gameplay. It is the only production runtime module using JavaScriptBridge. Headless editor checks still work. Embedding hosts may deny capture; Alt+mouse and middle-drag remain usable without it.

Saves are origin-local. Changing the host, browser profile or preview port does not migrate them. Test the same URL for reload persistence. Use isolated fixtures for corrupt/old-save tests, never a player's save.

## Verification and generated files

`python3 tools/web.py test` runs web behavior, terrain/save restoration, controller physics and integration. `--full` adds animation, five revision suites, smoke isolation and all three routes. Logs/reports go to `.build/`; subprocess and script errors fail the command. Checks have time limits so aborted coroutines cannot hang the workflow indefinitely.

The web suite covers immutable defaults, content-driven encounter restoration, per-character fade isolation and independent effect alpha. Existing suites cover quests, saves, action transitions and routes. Rendered browser checks remain necessary for capture, shaders, persistence and audio; headless success is not a performance measurement.

Build artifacts/templates are ignored. `python3 tools/web.py source` packages the project and available verification without engine binaries, import caches or build output. The previous Mac release remains a separate historical archive; this project has no app packager or native launcher.

Every build also runs `tools/check_export.gd` against the actual `.pck` from an isolated directory. It checks the title scene, actors and content while ensuring tools, tests and docs stay outside the shipped resource pack. A readable `credits.txt` is assembled beside the game for distribution.
