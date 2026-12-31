# Saltbound architecture contract

Godot 4.7.2 Standard, GDScript, desktop browsers. One Compatibility renderer in the editor and single-threaded web export. The game remains a complete short adventure with customization, investigation, preparation, combat, relationships and two endings.

## Ownership

| Module | Owns |
| --- | --- |
| `content/story.gd` | Dialogue, gift descriptions, clues, lore and epilogues |
| `content/island.gd` | Stable encounter IDs, positions, checkpoints and interaction locations |
| `content/defaults.gd` | Initial profile/preferences; callers duplicate before mutation |
| `content/controls.gd` | Input bindings, installed idempotently |
| `content/attacks.gd` | Every enemy strike and fighter: reach, timing, damage, and whether it can be parried |
| `content/villagers.gd` | Who lives in Nacre, the footpaths, and where each person is, what they do and what they say in every chapter |
| `content/nights.gd`, `content/wit.gd` | Words for the three memories; chapter titles, banter and death screens. None of it is voiced |
| `scripts/nights/` | The three playable memories, the harbor floor and the held sea |
| `content/low_road.gd`, `content/council.gd` | Words for the harbor floor; the elders, the neighbors who speak up and the epilogue |
| `scripts/spout.gd`, `scripts/nacre/court_tide.gd` | Thessa's waterspouts and the flooded court |
| `scripts/main.gd` | State, mode transitions, interactions and save/load orchestration |
| `scripts/save_data.gd` | Validate saves before changing the adventure |
| `scripts/browser_session.gd` | Pointer-lock loss, storage availability and loading progress |
| `scripts/camera_rig.gd` | Orbit, follow, collision and movement heading |
| `scripts/hero.gd` | Physics, buffers, facing, stats and action admission |
| `scripts/character_visual.gd` | Authored models, appearance and camera fading |
| `scripts/character_motion.gd` | Locomotion and displayed-pose transitions |
| `scripts/action_timing.gd` | Shared combat/animation timing |
| `scripts/directional_footwork.gd` | Bounded adaptation of existing lower-body clips |
| `scripts/melee_contact.gd` | Shared height, reach, facing and obstruction policy |
| `scripts/enemy.gd`, `scripts/fx.gd` | Enemy behavior, telegraphs and effects |
| `scripts/salt_bolt.gd`, `scripts/undertow.gd` | Attacks that travel: the cantor's bolt and Thessa's wave |
| `scripts/story_scene.gd` | The five directed scenes: shots, cues and the state each one leaves behind |
| `scripts/haptics.gd` | Controller vibration, through the Gamepad API on the web |
| `scripts/nacre/villagers.gd`, `villager.gd` | Routines, walking, fear, remarks and drawing of the villagers |
| `scripts/world.gd` | Scene composition, colliders and markers |
| `scripts/nacre/` | Terrain, sky, sea, weather, planting, rocks, asset kit, regalia, chains and the harbor after each ending |
| `tools/forge/` | Offline generation of everything in `assets/nacre/` |
| `scripts/interface.gd` | Creator, HUD, dialogue, journal and menus |
| `scripts/soundscape.gd` | Adaptive score, regional ambience, spatial cues, pause and dialogue mix using Stream playback |
| `scripts/spatial_audio.gd` | Moving projectiles, singing cantors, refuge fire and positional speech |
| `scripts/nacre/village_audio.gd` | Nearby chores, reactions and footsteps timed to villager animation |
| `web/shell.html` | Launch/progress/failure UI, canvas and fullscreen |

## Gameplay invariants

Movement follows camera yaw, never shake, pitch or dialogue framing. Only play mode routes camera input. Menus and focus loss clear transient actions and release the mouse. Browser pointer-lock loss pauses play. Alt+mouse or middle-drag provides a capture-free fallback.

Gameplay owns displacement, contact timing, costs and invulnerability. Animation never moves the physics body a second time. One sword follow-up may be buffered. Interruptions clear both the displayed action and pending contact. A blocked action cannot spend resources. Melee and targeting respect solid-world separation; gifts retain their independent radial policy.

Telegraphs are drawn from the same `content/attacks.gd` numbers that decide the hit. Coral means the strike can be parried, gold means it must be dodged; do not mark one as the other. Lock-on uses a sight line, not melee reach, so targets on higher ground stay selectable. Bolts and waves end with the fight that launched them.

A story scene must leave the same world behind whether it is watched or skipped. Save before starting one, because it moves the hero.

A memory borrows the island and gives it back. While one is open nothing is saved, the present's enemies are suspended, and the hero cannot fight or be hurt. Finishing, leaving, returning to the title or loading must all restore the same present.

Villagers are never saved: story flags decide where everyone is, so loading, skipping and walking there all end the same. They cannot be hurt and never gate progress. Only people who sit are solid, and only to the hero; everyone else steps aside. Keep them out of the foreground of portraits.

The camera's `configure`, `set_active`, `update`, `handle_input`, `movement_basis` and `reset_behind_character` methods are its director interface. The visual adapter exposes `configure`, `animate`, `play_action`, `cancel_action`, `set_movement`, `set_weapon_visible` and `set_camera_visibility`. Prepared Broad and Slender rigs are required assets. There is no legacy fallback.

## State and persistence

Modes: title, creator, play, scene, dialogue, journal, pause, dead and ending. A director transition controls actor activity, velocity, time scale and capture. A new adventure invalidates old delayed callbacks. Returning from the journal restores the conversation and selected choice.

Version-1 saves remain compatible. Encounter IDs/flags are persistent keys; never renumber them when rearranging content. Parsing validates types and finite values before mutating state. Temporary-file replacement keeps the last complete save intact. Browser IndexedDB stores Godot's `user://` files for this origin, with one adventure slot and separate settings. Unresolved guardian fights restart both sides; defeated guardians restore without replaying rewards. Identity never restricts gifts or relationships.

## Rendering and delivery

Use Compatibility-supported effects. Character fades use per-material ordered dithering; transient effects animate independent material alpha. Do not reintroduce GeometryInstance3D.transparency or Forward+-only environment effects. Retain original materials until deferred rendering updates finish. GPU-compressed imports retain original texture dimensions and source files.

Godot 4.7 Compatibility supports simplified SSAO and glow; `scripts/nacre/atmosphere.gd` uses both. Review lighting, geometry and materials together in the browser. See `RENDERING.md` for the current art direction and visual editing map.

Production exports contain runtime resources only. A static HTTP(S) host serves the unchanged exported files; the single-threaded export needs no SharedArrayBuffer, backend or isolation headers. No service worker is installed.

Tests use `.build/test-results/` fixtures, never player saves. Headless checks establish logic and state; the exported site must also be exercised for WebGL, input, storage, layout and loading. Record browser/hardware limits explicitly.
