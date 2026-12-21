# Web verification · 1.5

Verified December 16, 2026 with Godot 4.7.2 stable, its matching official single-threaded web template, and embedded Chromium. Historical reviews remain under `history/`.

## Automated gameplay checks

The full check run passed every non-route suite. Its first route exposed an obsolete straight-line waypoint crossing a new gate pier. After routing through the open harbor plaza, all three complete routes passed sequentially. Current reports total **857 passed, 0 failed**. These are headless engine assertions, not 857 browser interactions.

| Suite | Passed |
| --- | ---: |
| Adventure integration | 119 |
| Controls and camera | 57 |
| Animation regression | 220 |
| Tide, Ember and Veil routes | 126 |
| Focused control fixes | 32 |
| Focused combat fixes | 81 |
| Story/save fixes | 41 |
| Save isolation smoke | 3 |
| World fixes | 44 |
| Interface/layout fixes | 91 |
| Web behavior contract | 14 |
| Terrain/save restoration | 29 |

The revised routes use ordinary movement and combat inputs. They traverse the village, gather evidence/herbs, return to Ione, climb to the Moonwell and sanctuary, defeat all five enemies and reach the release ending. Each route passed 42 assertions. The adventure integration suite separately covers story branches and consequences.

Terrain checks validate sampled ground/collision agreement, ramp-following paving and path strips, landmark approaches and the retained main corridor. Save checks cover buried version-1 positions, valid elevated positions, checkpoints, enemy placement, boundary/fall recovery and corrupt input. They preserve identity, horizontal progress and resources. Character web/animation/combat checks cover material fade isolation, action transitions and repeated strikes.

Reports and isolated fixtures live under `.build/test-results/`. The source archive includes JSON reports under `verification/`, excluding save/settings fixtures. Import/export tolerates only sandbox-denied optional editor cache writes; other engine errors fail the workflow.

## Rendered browser review

The actual exported WebAssembly build was loaded over HTTP. This revision was reviewed at the title overview, the shoulder camera in the harbor, movement through the new gateway, camera orbit, the full harbor-to-sanctuary climb, pause/title navigation and both Broad and Slender creator previews. Cloth, stone, grass, trees, roofs, water and distant islands were inspected in the rendered scene. Continue restored the existing browser hero.

The first visual review caught correlated cypress placement that produced a helix, a regular crossed-wave sea pattern, overly pale distant mountains, and a pediment left at its former height. These were corrected before delivery. A local mesh assembly now places the sanctuary pediment at the same terrace elevation as its columns. Close-up review also exposed oversized quest labels near the camera; labels now scale with camera distance, hide behind the view and respect scene depth.

With dense vegetation, 4× MSAA and the new shadow settings, the embedded browser logged approximately 26–37 FPS during the observed harbor movement/orbit interval. This is a small, single-host observation, not a sustained benchmark or a minimum-hardware guarantee. The quality pass retains its geometry and texture detail.

This embedding host denied pointer lock with a browser document error; Alt plus mouse movement visibly rotated the camera. Unrestricted capture and physical middle-drag remain checks for a normal browser. No Godot shader/material errors were observed in the reviewed build. Prior web coverage includes dialogue, repeated attack input, journal, gift effects, fullscreen and reload persistence; see the preserved 1.4 report for that session's scope.

## Export and delivery

Every build imports, exports, checks resolved shell placeholders and loads the actual resource pack from an isolated directory. The pack probe creates the title/actors, finds story content and verifies that tests, tools, docs and web-shell sources are excluded. Readable credits and licenses ship beside the game. Distribution details and archive checks are recorded in `verification/web/distribution.json`.

No public deployment was created. Publish all files in `.build/web/` together to an HTTPS static host, enable HTTP compression, then test that actual URL. ZIP size is not a browser transfer measurement. Saves belong to the browser profile and origin; old desktop saves do not transfer automatically.

## Remaining coverage

Safari and Firefox, physical controllers, audio balance/latency, low-end GPUs, long-session memory behavior and hosted cross-browser persistence were not verified in this pass. The character bodies and motion clips are the existing authored assets; the mantle is cosmetic vertex motion, not collision-simulated cloth. Mobile/touch play and offline installation remain outside the desktop-browser target.
