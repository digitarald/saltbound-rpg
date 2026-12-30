# Verification · 2.0

Checked December 30, 2026 with Godot 4.7.2 stable on an Apple M4 Pro. **The 2.0 browser build has not been produced or run yet**: this machine has no web export templates. Everything below is native or headless. The last browser review covered [1.5](history/WEB_VERIFICATION_V1_5.md).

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

## Resource pack

`--export-pack Web` succeeded and `tools/check_export.gd` passed against the pack from an isolated folder. The pack is 101 MB, before the engine's `.wasm`. Most of it is already compressed, so HTTP compression will not shrink it much.

## Frame time

Average over 90 frames, 1280 × 720, vsync off, full detail, native: 11.2–16.4 ms across eleven viewpoints. The boss court (16.4 ms) and dock (15.4 ms) are the slowest. Turning environment detail off saved about 2.7 ms at the dock. Peak load is about 2,000 draws and 4 million primitives, against 3,493 draws and 18 million in 1.5. In a like-for-like capture harness the dock was slightly faster than 1.5, while the Moonwell, sanctuary and boss court were slower, because those areas used to be nearly empty.

## Still to verify

- WebGL shader behaviour, load time, memory and frame rate of the exported site in Chromium, Safari and Firefox.
- Low-end GPUs, and GPUs without S3TC texture support.
- Physical controllers, audio latency, long sessions and hosted save persistence.
