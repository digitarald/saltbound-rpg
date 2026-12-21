# Version 1.3 verification

807 checks pass across the original suites, all three routes and focused review regressions. See [the current verification](IMPROVEMENT_VERIFICATION.md) for changes, execution evidence and remaining native desktop limits. The material below records earlier revisions.

---

# Version 1.2 verification

All **516 checks pass**: 119 adventure integration, 57 controller/camera, 220 skeletal/action regression and 40 for each of the three input-driven adventure routes. Final native suite logs contain no errors, warnings, leaks or failed assertions. Current reports are included in the source archive’s verification folder.

The earlier controller expectations were updated where behavior intentionally changed: a fast follow-up is retained; vulnerable roll recovery is interrupted by hurt. Integration ability fixtures now wait for hit/gift recovery instead of issuing overlapping actions whose animations cannot play. The new suite measures the actual displayed skeletal poses and real damage contacts, rather than only action flags.

The browser review confirmed consecutive attack contact poses, moving attack layering and interruption motion on both rigs, followed by a live creator/harbor smoke test. See [ANIMATION_REVIEW.md](ANIMATION_REVIEW.md) for design, root cause, reproduction and limits.

The following section records the earlier 1.1 review and is retained as historical context.

---

# Saltbound independent QA review

5 December 2026 · Godot 4.7.2 stable, official macOS binary.

## Executed results

**293 automated assertions passed:** 118 full-scene integration checks, 120 navigation/combat route checks, and 55 isolated controller/camera checks. The final full-scene runs include both authored character bodies, the updated textured world, revised camera/input routing, and animation-aligned combat timings. All four `final-authored-*-console.log` files are clean: no errors, warnings, failed assertions, or shutdown leaks.

Evidence files are in `outputs/evidence/` beside the project directory.

| Suite | Passed | JSON evidence |
| --- | ---: | --- |
| Adventure integration | 118 / 118 | `adventure-test-report.json` |
| Tide / Broad route | 40 / 40 | `route-test-report.json` |
| Ember / Slender route | 40 / 40 | `route-ember-test-report.json` |
| Veil / Broad route | 40 / 40 | `route-veil-test-report.json` |
| Isolated controller and camera | 55 / 55 | `controls-test-report.json` |

## Playable route coverage

Each route walks the actual collision world with camera-relative movement and combat inputs on normal difficulty. It investigates all three clues, gathers all three herbs, returns to Ione, crafts oil, rests at the Moonwell, defeats four wraiths and the guardian, and reaches the release ending. Steering uses `camera_rig.movement_basis()`, matching the hero's yaw-only movement reference.

No test teleports, direct enemy damage, invulnerability, or health/stamina/focus overrides occur in these route runs. Direct interaction calls occur only after walking within interaction range. The game's own Moonwell recovery and sanctuary entrance remain intact.

| Gift / body | Walked | Sword inputs | Gift inputs | Dodge inputs | Enemies defeated | Final health |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Tide / Broad | 273.4 m | 40 | 13 | 1 | 5 | 100 |
| Ember / Slender | 219.0 m | 24 | 9 | 3 | 5 | 100 |
| Veil / Broad | 201.9 m | 51 | 12 | 1 | 5 | 100 |

The policy reads visible enemy telegraph timing and interrupts frequently. Zero damage in these runs is not a human difficulty assessment. Input counts describe attempted inputs, not guaranteed attacks. Fixed-step simulated time excludes reading, exploration, and deliberation.

## Integration and controller coverage

The full-scene harness verifies character creation with custom pronouns and Slender body selection; gameplay movement/melee; pause, dialogue, and journal input blocking; exact dialogue restoration after journal access; real hit feedback and reduced motion; three gifts; clues, lore, gathering, crafting, and both endings; death/retry; relationship choices that distinguish keepsake, friendship, and romance; optional preparation that does not block the guardian entrance; and persistent settings and progression.

Sixteen malformed-save cases verify rejection before changing the adventure. Valid saves normalize identity, bounds, and supplies. Older version-one saves without a body field load as Broad while retaining the other identity fields. Loading clears stale dialogue/journal continuations. Test saves and settings are isolated workspace fixtures; pre-existing fixture bytes are restored. The harness refuses ordinary player save paths.

Both bodies are verified as actual skinned rigs with `Skeleton3D` and `AnimationPlayer`: 65 bones and 11 authored clips. Attack playback changes 34 bone poses. Running selects the authored clip without moving the visual root; death holds; revival restores armed or unarmed idle according to weapon visibility. These checks do not rely on the former procedural mesh hierarchy.

The separate 55-check controller suite exercises real physics movement, action buffering, sword contact damage, menu gating, synthetic mouse/right-stick input, yaw-stable movement, camera occlusion, and reduced motion. It measures a 3.19998 m roll, a 0.34 s invulnerability window within 0.66 s recovery, and unchanged light/finisher damage of 18/29. Physical controller hardware is not covered.

Integration uses fixture teleports and deterministic damage for quest-state coverage; the route suite provides actual traversal/combat coverage. Both runners explicitly release audio and drain the mixer before quitting.

## Resolved regressions

| Finding | Verified correction |
| --- | --- |
| Journal lost the originating conversation | Return restores the exact dialogue and offered choices; combat remains paused |
| Accepting a keepsake implied a relationship | Keepsake, friendship, and romance produce distinct flags and journal entries |
| Malformed saves could partially change state | Validation completes before mutation; old body-less saves migrate safely |
| Menu input could become a gameplay action | Modal input and buffered-action gates are exercised |
| Animation and combat timing differed | Readable authored attack/roll recovery preserves contact damage and bounded roll distance |
| Body replacement emitted invalid material RID errors, including browser GL | Redundant sword surface overrides were removed; only dye materials are overridden; final integration and all routes have clean logs |

Earlier `authored-*` logs retain the material diagnostics as historical evidence. They are superseded by the clean `final-authored-*` runs.

## Rendered evidence and remaining scope

Separate browser review has rendered both body types and the PBR-textured world. This is WebGL visual evidence, not a native macOS GPU benchmark. The embedded browser refused pointer capture; native pointer capture has not been verified by headless tests. Native Metal rendering, packaged-app graphical launch, physical controller behavior, audio balance, and human difficulty/readability remain manual checks. Automated passes do not certify human enjoyment or native performance.

## Reproduction

From the project parent, use the installed official engine:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path saltbound -- --autotest
/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 --path saltbound -- --routetest --route-affinity=0
/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 --path saltbound -- --routetest --route-affinity=1
/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 --path saltbound -- --routetest --route-affinity=2
/Applications/Godot.app/Contents/MacOS/Godot --headless --path saltbound --script res://tests/controls_test.gd
```

Integration accepts `--evidence=/absolute/path` after the user-argument separator. Its watchdog is 100 seconds; route tests have a 70-second real-time bound. An explicit absolute `--log-file` path may be used in sandboxed environments.
