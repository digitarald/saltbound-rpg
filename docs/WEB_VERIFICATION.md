# Verification · 2.0

Checked December 30, 2026 with Godot 4.7.2 stable, its official single-threaded web template (checksum matched `.github/godot-release.json`) and embedded Chromium 156 on an Apple M4 Pro. The [1.5 review](history/WEB_VERIFICATION_V1_5.md) is kept for comparison.

## Chapter and Council voices · December 31, 2026

The export checks 478 recordings against 367 authored entries. All 207 earlier recordings retained their original file hashes. The new lines add 19 minutes and 59 seconds across alternate paths. A single playthrough hears only the choices it reaches.

Three private Chromium rehearsals passed 410 checks across 98 playbacks of 90 distinct clips. We matched the game’s Web Audio output against the shipped MP3s, including their starts and tails. The first run covered the four chapters, the Bell oath, pausing, subtitle changes, the elders and Petra. The second put six calls and the hero’s reply into the flooded fight, checked Lia’s silent gesture, then read two different epilogues. The third replayed the boat after reducing how much the rising water masked Psamathe’s last words by 8.4 dB.

No samples clipped. The second capture had two short interruptions of 37 and 48 ms during the boat ride and the battle transition. Both lines finished with every word intact. These were staged routes with real playback, not a timing guarantee for other browsers or output devices.

## Sound pass

Captured the game’s Web Audio output at 48 kHz from an isolated copy of the release export in Chromium. A scripted rehearsal walked from the pier to the market, played the fight through the flooded second phase, then played the decision and both complete endings. The second choice used a staged return to the decision. The script also sampled all three memories and the Low Road. It skipped travel and some dialogue between cues. The test harness and its separate save files stay out of the shipped pack.

- The first surge warning led the water by 1.71 seconds. All three geyser warnings and their three bursts played. The fight needed no extra health from the rehearsal script.
- In the bell memory, three strikes, thunder, the wall and the final clapper were audible in order. The clapper left a deliberate silence. The chain moved from dragging to straining and back before the lock.
- The Low Road wall was lowered by 9.4 dB at the same distance to leave room for the three different wreck effects and the mooring release.
- The rehearsal captured the browser output digitally. It does not measure hardware latency, headphone balance or speaker translation. The embedded browser still refused pointer lock.

A second pair of local runs gave twenty shaders fresh cache keys. Waiting for warmup stopped the loading screen from playing short bursts of music. Drawing the actual guardian on the warmup layer reduced the longest near-silent interval at her first close-up from 235 ms to 25 ms in those runs. The check uses 5 ms windows below 0.0004 peak amplitude in both channels. The measurement covers interruptions in a continuous mix. Short gaps can still occur at transitions. The harness forces a restart between unrelated states.

## The three nights

`tests/nights_test.gd` enters, abandons and finishes each memory, returns to the title from inside one, and compares the present before and after: position, health, enemies, hour, water level and neighbours. It also checks that nothing inside a memory is saved, that each favor works once per attempt, and that saves made before the memories existed still open and finish. A walking bot played all three from start to end in native runs.

In the browser: the title, a new journey, continuing a save, the death screen, entering the first night, its opening scene, its first moments of play, and leaving through the pause menu. No engine, script or shader errors were logged. The embedded pane refuses mouse capture, which the game reports and works around. The later audio rehearsal sampled the second and third nights as well.

First night in play, 1368 × 1670 canvas: median 8.3 ms, 95th percentile 9.1 ms, over 240 frames.

First-visit loading was not measured reliably: the window was throttled in the background for part of each load. Two shaders were added to the warm-up, so expect it to be slightly longer than before.

## Fights, the harbor floor and the elders

`tests/low_road_test.gd` walks the harbor floor on foot with each gift, start to finish, and takes every wrong turn: defeat, the wrong post, waking the sleepers, missing the boat, leaving early and returning to the title. `tests/council_test.gd` checks that evidence is offered only when it was found, that each decision survives saving and loading, that every neighbor can be reached, and that the endings differ. `tests/combat_test.gd` covers the encounter ideas, the waterspouts and the flood. The results below include these three suites.

The three scripted routes finish without dying, taking between 52 and 109 damage.

In the browser: continuing a save beside the ring, the sea stepping back, the first moments on the harbor floor and casting a gift there, and confronting the elders. Harbor floor in play, 1368 × 1670 canvas: median 8.3 ms, 95th percentile 9.9 ms, over 199 frames. The audio rehearsal subsequently covered the flooded court, the refill on the ride home and both epilogues.

## Villagers

Checked in the same browser with the villagers added: title, creator, arrival scene, opening dialogue and standing in the harbor while people work, walk past and speak. No engine, script or shader errors were logged. The refuge, both mornings after, and people fleeing a fight were checked in native captures and by the suite, not in the browser.

| Scene, 2560 × 1440 canvas | Median | 95th percentile |
| --- | ---: | ---: |
| Title | 9.7 ms | 17.7 ms |
| Harbor in play | 15.9 ms | 25.1 ms |

Six-second samples. Hiding the villagers in a native run at the same size changed the dock median by less than 1 ms, which is within the noise of that run. Their script takes 0.08 ms a frame. First-visit loading was not measured again.

## Combat and story scenes

Checked in the same browser after the combat, scene and sound work was combined. Played: the arrival, Thessa's awakening, both endings, a lancer fight, and Thessa's fight with lock-on. No engine, script or shader errors were logged. The subsequent sound pass covered her second phase. The cantor, parry and perfect dodge also have native checks.

| Scene, 2560 × 1440 canvas | Median | 95th percentile |
| --- | ---: | ---: |
| Title | 9.2 ms | 17.1 ms |
| Arrival scene | 8.4 ms | 17.6 ms |
| Awakening scene | 8.4 ms | 17.3 ms |
| Freed ending, harbor flooding | 8.5 ms | 17.5 ms |
| Lancer fight by the bell | 16.6 ms | 24.1 ms |
| Thessa's fight | 8.8 ms | 17.3 ms |

These are short samples of 2 to 12 seconds, so compare them with the table below only loosely. The longest single frame was 100 ms.

Two faults found this way are fixed and now have checks: a new story was not saved until after the opening conversation, and lock-on failed from the steps below the court.

## In the browser, before combat and sound changed

Played from `python3 tools/web.py serve`: title, character creator, opening dialogue, walking from the harbor, sword and gift, a restored save, the boss fight and the pause menu. The picture matches the native build, with no shader or engine errors. This embedded browser refuses mouse capture, so the fallback notice appeared, and captured mouse look was not tested.

Frame time on a 2560 × 1440 canvas (1280 × 720 at double density):

| Scene | Median | 95th percentile |
| --- | ---: | ---: |
| Title | 12.3 ms | 17.8 ms |
| Character creator, wide | 13.3 ms | 21.7 ms |
| Character creator, close-up | 12.7 ms | 21.2 ms |
| Opening dialogue | 14.0 ms | 22.2 ms |
| Walking in the harbor | 15.3 ms | 24.4 ms |
| Boss fight | 10.9 ms | 20.3 ms |

Measured after the character overhaul. Medians are within 1 ms of the build before it (12.8, 13.2, 14.6 and 11.6 ms for title, creator, walking and boss). The slowest 5% of frames are longer than before (14.2–17.4 ms then). The cause was not isolated.

The first browser run took 33.7 ms on the title. The 3D view is now capped at about 2.3 million pixels, or 1.25 million with dense vegetation off. Text stays at full density.

**Loading, without download time, measured before the new combat shaders and sound:** about 28 s on a first visit and 6 s on a return visit. Nearly all of the first is the browser compiling 243 shader programs (205 before skin, eyes, hair and clothing got their own shaders) one by one. `scripts/nacre/warmup.gd` does this behind the loading page and reports progress. Before that, the page froze for 19 s and combat would have compiled more shaders mid-fight. The longest remaining stall is 7.3 s, while the world is built. Entering the boss fight caused one 0.7 s hitch.

The first-visit figure comes from a test page that altered every shader on each load to defeat browser caches.

## Gameplay checks

The full suite (`python3 tools/web.py test --full`) and final mixer rerun passed **2,916 checks** across 31 Godot suites and 20 offline voice tests. Save fixtures for the memories, Council and Low Road live in separate folders under `.build/test-results` so they work with a read-only user data directory.

| Suite | Passed |
| --- | ---: |
| Adventure integration | 123 |
| Combat | 67 |
| Story scenes | 42 |
| Villagers | 144 |
| Memories | 512 |
| Low Road | 199 |
| Council | 141 |
| Controls and camera | 57 |
| Animation regression | 226 |
| Tide, Ember and Veil routes | 126 |
| Mixer and acoustics | 277 |
| Night, shore, village and combat audio | 188 |
| Offline voice pipeline and casting | 20 |
| Recorded chapter timing and choices | 178 |
| Council, ridge and epilogue playback | 176 |
| Voice, dialogue camera and performance | 82 |
| Focused control fixes | 32 |
| Focused combat fixes | 81 |
| Story/save fixes | 41 |
| Save isolation smoke | 3 |
| World fixes | 31 |
| Interface/layout fixes | 124 |
| Web behavior contract | 17 |
| Terrain/save restoration | 29 |

The world suite has 31 checks, down from 44. It was rewritten because it inspected scenery that no longer exists; it now covers the pier, trees, colliders, planting exclusions, paving gaps and terrain collision.

## Download

With voices and sound the game pack is about 153 MB. The engine `.wasm` is a separate 40 MB (about 10 MB gzipped). The pack is mostly compressed already, so HTTP compression will not shrink it much. The pack passes `tools/check_export.gd` from an isolated folder.

## Native frame time

Average over 90 frames, 1280 × 720, vsync off, full detail, native: 11.2–16.4 ms across eleven viewpoints. The boss court (16.4 ms) and dock (15.4 ms) are the slowest. Turning environment detail off saved about 2.7 ms at the dock. Peak load is about 2,000 draws and 4 million primitives, against 3,493 draws and 18 million in 1.5. In a like-for-like capture harness the dock was slightly faster than 1.5, while the Moonwell, sanctuary and boss court were slower, because those areas used to be nearly empty.

## Still to verify

- Safari, Firefox and Windows. Shader compilation there can be slower than on this Mac.
- The hosted site: real download time and save persistence.
- Low-end GPUs, and GPUs without S3TC texture support.
- Captured mouse look, physical controllers and their vibration, audio latency and long sessions.
