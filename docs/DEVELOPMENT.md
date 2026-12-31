# Extend Saltbound

Run `python3 tools/web.py dev`. For fast iteration, import `project.godot` in Godot and run `scenes/main.tscn`. Both previews use Compatibility. Re-export and refresh the browser to validate shipping behavior.

## Add or move an encounter

Edit `content/island.gd`. Each `ENCOUNTERS` record has a stable save ID, a kind understood by `Enemy.configure`, and a position:

```gdscript
{"id":"wraith_marsh_east","kind":"wraith","position":Vector3(18,0,-15)}
```

The director creates it when the investigation begins, connects defeat, and records that ID in save flags. Use a new ID for new content. Moving an encounter preserves its state; renaming its ID makes old saves treat it as new. Adding one changes difficulty and route expectations: update those checks deliberately and play the approach. Avoid blocking roads and interaction points.

`POINTS` defines interaction/marker locations, not every decorative mesh. Landmarks are hand-composed in `world.gd`; move their geometry too when relocating a clue. `ARRIVAL`, `MOONWELL_CHECKPOINT`, `HUNT_CHECKPOINT` and `GUARDIAN` keep repeated spawn coordinates together. This remains one authored island, not a general level editor.

## Add or tune an enemy strike

`content/attacks.gd` lists every strike with its shape, reach, timing, damage and whether it can be parried. `PATTERNS` puts strikes in order for each kind of fighter and `FIGHTERS` holds health, speed and sight. The ground mark and the hit test both read these numbers, so there is no second place to update. A new motion needs a clip in `tools/forge/moves_data.gd`. Run `tests/combat_test.gd` and all three routes afterwards.

An encounter's `twist` in `content/island.gd` gives a fighter one extra rule (`shield`, `mend`, `ambush`, `captain`), implemented in `enemy.gd`. Keep it to one idea per encounter, and give a new rule one sentence in `Wit.LESSONS`.

## Change a story scene

Each scene in `scripts/story_scene.gd` is a list of shots, cues and ramps with times in seconds. Put lasting changes where skipping also reaches them, and run `tests/scenes_test.gd`, which compares the watched and skipped results.

## Change or add a memory

`content/nights.gd` holds each night's title, goals, lines and reward text. `scripts/nights/` holds one script per night, built on `night.gd`: `_stage` sets the island, `compose` directs its short scenes, `start` and `_tick` run the playable part. Put anything you add to the world through `keep()` so it leaves with the memory. Villagers are borrowed with `town.remember()` and go home by themselves.

`main.gd` owns the way in and out (`enter_night`, `leave_night`, `_wake`). Nothing is saved while a night is open. Run `tests/nights_test.gd` to enter, finish and abandon each one and compare the present before and after.

The three memories, the Low Road, Council exchanges, ridge calls and epilogues use prerecorded dialogue with optional subtitles. After editing a line, run `python3 tools/voice/record.py plan` to review the cast locally. Follow the [recording guide](VOICE_ACTING.md) to record missing takes with `--chapters`. Recording uses API credits. Until the recording is ready, the game shows the written line.

A place in the present, like the harbor floor, uses the same base with `waking = true`: the hero stays armed and can be hurt, `bounds()` says where they may walk, and defeat returns them to where they came in.

To add a neighbor who can be won over, add them to `Council.VOICES`, and give them a line in `recalls()`. `tests/council_test.gd` checks that they can be reached.

## Add dialogue or a consequence

`content/story.gd` returns speaker/body/choices dictionaries. `_choice(id, label, detail)` supplies a stable action ID. Add its consequence to `main.gd`'s `_on_choice`: set a boolean flag, update a checkpoint, or open the next dialogue. Presentation belongs in `interface.gd`; save-affecting behavior belongs in the director.

Update the objective when a new quest stage needs guidance. Keep consequences readable before committing them. Adding lore requires an interaction point/prop and an interaction branch, not only journal prose. Gift names and explanations already come from `Story.AFFINITIES`.

## Change controls or balance

Bindings live in `content/controls.gd`. Add the action there, consume it in its actor/director, and update UI hints and the player guide. `install()` is idempotent because fixtures and scene reloads invoke it repeatedly.

Movement/resource constants are near the top of `hero.gd`. `action_timing.gd` shares action timing; change contact and animation together. Enemy strikes and stats live in `content/attacks.gd`, phases in `enemy.gd`. Keep hit logic out of effects and shaders. Run controller and animation checks when changing an action window.

## Change characters, textures or scenery

The two runtime rigs, textures, licenses and provenance are under `assets/characters/`. Appearance palettes live in `character_visual.gd`. The adapter expects the prepared rig and clip metadata, not an arbitrary downloaded model. `tools/assets/inspect_characters.gd` inspects glTF; `prepare_characters.gd` accepts JSON describing obtained source paths, material roles and exact clip mappings. The original vendor archives are not bundled. See [character provenance](../assets/characters/README.md).

`bronze_sword.scn` is the extracted original sword used by preparation. Replace it and rebuild both hero bundles to change the sword. Routine edits need no asset rebuild. Preserve resource UIDs when moving files. Edit texture import choices in source-adjacent `.import` files, not generated `.godot/` data.

Scenery placement is assembled in named sections of `world.gd`; the assets it places are forged by `tools/forge/` and loaded through `scripts/nacre/kit.gd`. See the [rendering map](RENDERING.md) before editing. Add grass exclusions around solid props and review from the shoulder camera with dense vegetation both on and off.

`content/topography.gd` reads the forged heightfield. The same samples drive the visible ground, collision, planting and sea depth. `height_at` returns the walking surface; it is negative over the seabed, so the pier uses its own deck height. Update landmark and checkpoint heights in `content/island.gd` when changing the terrain, and test old saves afterwards.

Village walls are real obstacles. Update walked-route waypoints when a new garden or gateway changes the natural approach, and verify that the player can still reach every clue. Keep stable encounter IDs and interaction IDs even when changing the scenery.

## Change the villagers

`content/villagers.gd` holds everything about them: `NODES` and `LINKS` are the footpaths, and `ACTS` gives each person a place, a facing, an activity and lines for each chapter. Add a `round` to send someone between several places. Run `tests/villagers_test.gd` after any change to it or to the scenery; it reports anyone who stands in a wall, overlaps a neighbour, blocks a checkpoint or cannot walk to their post.

## Browser boundary

`web/shell.html` is plain HTML/CSS/JavaScript using Godot export placeholders. Edit it instead of generated `.build/web/index.html`. It launches on a click, handles loading/errors and exposes fullscreen. No framework, bundler or server API is involved.

`browser_session.gd` listens for pointer-lock loss so browser Escape pauses gameplay. Only this module and `haptics.gd` use JavaScriptBridge. Headless editor checks still work. Embedding hosts may deny capture; Alt+mouse and middle-drag remain usable without it.

Saves are origin-local. Changing the host, browser profile or preview port does not migrate them. Test the same URL for reload persistence. Use isolated fixtures for corrupt/old-save tests, never a player's save.

## Verification and generated files

`python3 tools/web.py test` runs web behavior, terrain/save restoration, controller physics, villagers and integration. `--full` adds animation, combat, story scenes, dialogue, voice, sound, five revision suites, smoke isolation and all three routes. Logs/reports go to `.build/`; subprocess and script errors fail the command. Checks have time limits so aborted coroutines cannot hang the workflow indefinitely.

The web suite covers immutable defaults, content-driven encounter restoration, per-character fade isolation and independent effect alpha. Existing suites cover quests, saves, action transitions and routes. Rendered browser checks remain necessary for capture, shaders, persistence and audio; headless success is not a performance measurement.

Build artifacts/templates are ignored. `python3 tools/web.py source` packages the project and available verification without engine binaries, import caches or build output. The previous Mac release remains a separate historical archive; this project has no app packager or native launcher.

Every build also runs `tools/check_export.gd` against the actual `.pck` from an isolated directory. It checks the title scene, actors and content while ensuring tools, tests and docs stay outside the shipped resource pack. A readable `credits.txt` is assembled beside the game for distribution.
