# Saltbound 1.3 — review fixes and verification

The five-part review's 16 main findings are addressed. This revision keeps the existing adventure, licensed assets, version-1 saves and animation architecture, and completes the missing input, collision, state restoration and reading behavior.

## Changes and acceptance

| Area | Result | Focused evidence |
| --- | --- | --- |
| Controls and camera | Exhaustion latches until 24 stamina; release/repress and menus cannot bypass it. V toggles a 1.7 m/s walk; left-stick press sprints. Mouse and stick honor sensitivity. A close camera fades the hero and sword, restoring opacity on return. | 32 controller assertions |
| Combat and animation | Shared contact validation blocks solid-world and invalid-height melee; targeting follows the same policy. Enemies steer around local obstacles. Finisher admission requires 15 stamina. Directional attacks adapt the lower-body foot path to retreat/strafe while keeping upper-body facing. | 81 combat assertions plus the existing 220 skeletal assertions |
| Story and persistence | Interrupted guardian fights restart both sides coherently. A defeated guardian awaiting a choice restores without rewards/callbacks. Missing truth directs to Ione. Iris recaps reflect the conversation heard. Old Moonwell checkpoints migrate clear of the new collider. | 41 progression/input assertions plus 3 smoke-isolation assertions |
| World | Trunks, columns, shrine and mural block hero/camera. Dock and paving align within 6 mm of the floor; groundcover avoids the deck. Foliage base color uses world-space orientation. Useful corridors remain traversable. | 43 world assertions; inspected 20,000 planted clumps and 1,335 pavers |
| Interface | Explicit controller accept/cancel, sensible initial and restored focus, prose scrolling, active-device prompts, 20% text scaling across labels/buttons/form controls, wrapped choices, and clear save-replacement confirmation. | 91 UI assertions, including a controller-only modal journey and actual logical 1440×900, 1440×868 and 1024×768 layouts |

The finishers' cost correction is owned by the controller; the shared melee policy is owned by combat. Both are included once in the totals below. The new supporting modules are `melee_contact.gd` and `directional_footwork.gd`, keeping contact policy and procedural leg adjustment out of the adventure director.

## Combined native verification

**807 checks passed, zero assertion failures:**

| Suite | Passed |
| --- | ---: |
| Original adventure integration | 119 |
| Original controller/physics | 57 |
| Original skeletal animation | 220 |
| Tide, Ember and Veil input-driven routes | 120 |
| New controller fixes | 32 |
| New combat fixes | 81 |
| New progression and input fixes | 41 |
| New smoke-path isolation | 3 |
| New world fixes | 43 |
| New interface fixes | 91 |
| **Total** | **807** |

These are native Apple Silicon Godot 4.7.2 headless checks. Final retained test logs have no engine errors or warnings. Tests use isolated workspace save/settings fixtures. The three routes walk the actual island, investigate, gather, craft, defeat four wraiths and the guardian, and reach an ending through real movement/combat input without teleports or combat cheats. They are automated policies, not a human difficulty assessment.

The final Tide route was repeated after the final enemy direct-steering correction. Later dock/paver and UI-hint changes affect presentation only and have their own focused checks. An early integration invocation used accelerated fixed-frame time, which is incompatible with that suite's real-time hitstop assertion; rerunning its documented normal-time command passed all 119. Gameplay was not changed to hide that test-invocation mismatch.

## Rendered inspection and limits

The Godot 4.7.2 Web Editor's Compatibility renderer was used to inspect both rigs advancing, retreating and stepping left/right during repeated attacks, including paused poses and recovery. The authored upper body stayed oriented while lower-body poses changed with travel. Character creation, larger text, settings scrolling, arrival dialogue, walking and the landing were also exercised. This pass caught grass intersecting the lowered deck and a clipped creator hint; both received additional fixes and regression coverage.

A fresh final project import confirmed the reading hint above the creator form with larger text enabled and the grass-free dock under dense vegetation. The native layout assertions cover the complete creator controls at the stated viewport sizes; the Web Editor's surrounding tab bar can crop the bottom edge of its embedded game canvas.

Directional footwork is a bounded procedural adaptation of the existing forward clips, not newly authored backward/strafe motion or terrain foot placement. The leg solver preserves its incoming foot height; pose-entry blending can differ from forward-only motion. The three combo stages still share one authored sword clip. Distinct cuts remain an asset/content opportunity, not an unresolved replay bug.

Native Metal pixels, close-camera transparency appearance, high-refresh frame pacing, physical-controller hardware, Intel execution and subjective audio remain unverified in this environment. Compatibility inspection does not certify those native behaviors. No new minimum-spec or frame-rate promise is made.

## Release verification

The release tool builds universal Apple Silicon/Intel launcher and engine binaries, keeps the nested vendor engine signature intact, signs the outer bundle locally and verifies the archive after extraction. Its smoke script loads the packaged entry scene using isolated paths, then drains audio before exiting. The app remains ad-hoc signed, not Developer ID notarized. Exact release verification and hashes are recorded beside the delivered archives.

The editable source includes the focused `tests/fixes_*.gd` suites, the existing integration/routes, a directional animation gallery, asset licenses, and final verification reports. Earlier observational review probes are retained in the separate review evidence archive rather than cluttering the game's assertion suites.
