# Verification · 2.0

Checked December 30, 2026 with Godot 4.7.2 stable, its official single-threaded web template (checksum matched `.github/godot-release.json`) and embedded Chromium 156 on an Apple M4 Pro. The [1.5 review](history/WEB_VERIFICATION_V1_5.md) is kept for comparison.

## In the browser

Played from `python3 tools/web.py serve`: title, character creator, opening dialogue, walking from the harbor, sword and gift, a restored save, the boss fight and the pause menu. The picture matches the native build, with no shader or engine errors. This embedded browser refuses mouse capture, so the fallback notice appeared, and captured mouse look was not tested.

Frame time on a 2560 × 1440 canvas (1280 × 720 at double density):

| Scene | Median | 95th percentile |
| --- | ---: | ---: |
| Title | 12.8 ms | 14.4 ms |
| Character creator | 13.2 ms | 16.0 ms |
| Walking in the harbor | 14.6 ms | 17.4 ms |
| Boss fight | 11.6 ms | 14.2 ms |

The first browser run took 33.7 ms on the title. The 3D view is now capped at about 2.3 million pixels, or 1.25 million with dense vegetation off. Text stays at full density.

**Loading, without download time:** about 26 s on a first visit and 7 s on a return visit. Nearly all of the first is the browser compiling 205 shader programs one by one. `scripts/nacre/warmup.gd` does this behind the loading page and reports progress. Before that, the page froze for 19 s and combat would have compiled more shaders mid-fight. The longest remaining stalls are 6.4 s while the world is built and 1.4 s at the end. Entering the boss fight caused one 0.7 s hitch.

The first-visit figure comes from a test page that altered every shader on each load to defeat browser caches.

## Gameplay checks

All suites of `tools/web.py test --full` passed, run side by side with that tool's own failure rules: **845 passed, 0 failed**.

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
| World fixes | 31 |
| Interface/layout fixes | 91 |
| Web behavior contract | 15 |
| Terrain/save restoration | 29 |

The world suite has 31 checks, down from 44. It was rewritten because it inspected scenery that no longer exists; it now covers the pier, trees, colliders, planting exclusions, paving gaps and terrain collision.

## Download

The pack is 101 MB and the engine `.wasm` 40 MB (about 10 MB gzipped). The pack is mostly compressed already, so HTTP compression will not shrink it much. The pack passes `tools/check_export.gd` from an isolated folder.

## Native frame time

Average over 90 frames, 1280 × 720, vsync off, full detail, native: 11.2–16.4 ms across eleven viewpoints. The boss court (16.4 ms) and dock (15.4 ms) are the slowest. Turning environment detail off saved about 2.7 ms at the dock. Peak load is about 2,000 draws and 4 million primitives, against 3,493 draws and 18 million in 1.5. In a like-for-like capture harness the dock was slightly faster than 1.5, while the Moonwell, sanctuary and boss court were slower, because those areas used to be nearly empty.

## Still to verify

- Safari, Firefox and Windows. Shader compilation there can be slower than on this Mac.
- The hosted site: real download time and save persistence.
- Low-end GPUs, and GPUs without S3TC texture support.
- Captured mouse look, physical controllers, audio latency and long sessions.
