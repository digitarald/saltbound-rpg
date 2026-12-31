# Sound handoff · what combat, the story scenes and the villagers still need

Written December 31, 2026 against `main` at `89d51fc`, for whoever works on sound next. Read [SOUND.md](SOUND.md) first: it describes the system as it is. This page lists only what is missing or wrong.

The 59 effects, four beds and four music loops were made for an earlier version of the game. Combat, five directed scenes, weather, the two changed harbors and fourteen villagers came afterwards. They reuse old cues or make no sound.

**How this was checked.** The game was run in real time without a display while every clip, bed and music change was logged, and the call sites were read. **Nobody has listened for this review**, so it says nothing about how good a sound is. Trust your ears over the suggested cues.

## Order of work

| | Item | New recordings | Size |
| --- | --- | --- | --- |
| **1** | [Endings play the temple's ambience over the harbor](#1-the-endings-are-heard-from-the-wrong-place) | None | Small |
| **1** | [Flooded streets sound dry](#2-flooded-streets-sound-dry) | None | Small |
| **1** | [The first walk down the pier is silent](#3-the-first-walk-is-silent) | None | Small |
| **1** | [Thessa's wave cannot be told from her slam](#4-attacks-you-cannot-tell-apart-by-ear) | 2–3 cues | Medium |
| **2** | [The sea returns, and the reef rises, in silence](#5-the-two-endings-have-no-event-sounds) | 4–5 cues | Medium |
| **2** | [The storm has no sound](#6-the-storm-is-silent) | 1 bed, 2–3 cues | Medium |
| **2** | [Fourteen people work without a sound](#7-the-village-is-silent) | About 10 cues, 1 loop | Large |
| **2** | [Parry, perfect dodge and riposte](#8-combat-rewards-borrow-other-sounds) | 3–4 cues | Small |
| **3** | [Lancers, cantors and footsteps](#9-enemies-share-one-voice) | 5–6 cues | Medium |
| **3** | [Music that follows the new story beats](#10-music) | Stems or stingers | Large |
| **Decision** | [Voices for the villagers](#11-villager-voices-ask-first) | 78 lines | Large |

Priority 1 is wrong or affects fairness. Priority 2 is where players will notice the silence most. Items 1 to 3 need only code, so start there.

## Priority 1

### 1. The endings are heard from the wrong place

`scripts/main.gd:334` passes `hero.position` to `sound.direct()`. In both endings the hero stays in the sanctuary while the camera cuts to the harbor. The log shows `temple 1.0, harbor 0.0, surf 0.1` from the first frame of the scene through the closing words. The sea floods the town to the sound of a marble court.

- **Fix:** in `scene` and `ending` modes, choose the ambience from the camera's position. The bed crossfade takes 1.5 s, which is slow for a hard cut, so allow a faster one there.
- **Cuts to the harbor:** 9.0 s when Thessa is freed, 9.2 s when she is severed.
- **Done when:** `surf` and `harbor` lead from that cut until the ending closes, watched or skipped, and a test covers it.

### 2. Flooded streets sound dry

`scripts/nacre/acoustics.gd:15` compares the ground with the constant `SEA_LEVEL`. After Thessa is freed, the water stands 1.6 m higher. All 650 sampled points between the quay and the square are then under water, and all 650 still return stone, grass or sand.

- **Fix:** take the current level into account: `SEA_LEVEL + world.aftermath.level`. The four `water` steps already exist. The pier must stay wood.
- **Also:** `Acoustics.ambience()` knows nothing of the flood. More `surf` in the lower streets would suit it.
- **Done when:** steps in the flooded square splash, in a new game they do not, and a loaded save behaves the same.

### 3. The first walk is silent

The arrival scene follows the hero's boots down the pier from 2.4 s, and not one step is played. `_on_footstep()` in `scripts/hero.gd` requires `enabled`, which is off during scenes.

- **Fix:** also allow steps while a scene moves the hero (`stage_speed > 0`). The gait already emits them on time.
- **Worth adding:** rope and hull creaks for the ship close by. `rigging` only plays in `play` mode.

### 4. Attacks you cannot tell apart by ear

These are the logged cues for each of Thessa's attacks:

| Attack | Answer | Warning | Strike |
| --- | --- | --- | --- |
| Sweep, lance | Parry or dodge | `growl` | `roar` |
| Second sweep of a pair | Parry or dodge | `growl` at about 1.75× pitch | `roar` |
| Slam | Dodge **now** | `strain` | `slam` |
| Wave (`undertow`) | Dodge **when it arrives**, up to 1.4 s later | `strain` | `slam`, then nothing |

- **The wave** needs its own warning and a rushing sound that travels with the crest. The front moves 8.5 m/s, out to 12 m. Hook: `scripts/undertow.gd`. `arrives_in(hero.position)` already gives the seconds until it hits.
- **The second sweep** squeezes a 0.92 s growl into 0.55 s, so it may sound comical. Listen first, then consider a short grunt.
- **The cantor's bolt** flies silently at 10.5 m/s, bursts silently, and comes back silently at 1.7× speed after a parry. Hook: `scripts/salt_bolt.gd`, in `launch`, `parried` and `_break`.
- **The wraith's backhand** lands 0.56 s after its warning starts, but the `inhale` clip lasts 0.95 s and runs past the blow. Only the Guardian's warnings are fitted to the attack. Consider doing the same in `emit_at` for `wraith_windup`.

Keep the current split: strikes that must be dodged warn with a chain, and strikes that can be parried warn with a growl. It matches the gold and coral ground marks in [CONTRACT.md](CONTRACT.md).

### 4b. The three nights are nearly silent

New since this document was first written. `scripts/nights/` plays three memories using only borrowed cues.

| Moment | Where | Plays now | Needs |
| --- | --- | --- | --- |
| A nine-metre wave held over the harbor | `sea_wall.gd`, all of night one | The normal harbor ambience | A continuous, huge, muffled water wall that strains as `strength` drops |
| A surge breaking loose | `net.gd` `_surge` | `guardian_slam` | A rush with a clear lead-in; the player dives by it |
| Cutting the net | `net.gd` `_cut` | `sever` | Wet rope parting |
| Ringing the bell with its clapper | `bell.gd` `_ring` | `clue_bell` | The bell as it was: full and bright |
| Thunder on the Styx oath | `bell.gd`, scene `oath` | `guardian_slam` | Real thunder, one second after the flash |
| Removing the clapper | `bell.gd`, scene `close` | `sever` | Iron leaving bronze, then nothing at all |
| A chain crawling, held, then closing | `chain.gd` `_tick`, `_close_link` | `guardian_windup`, `guardian_hit` | Links dragging, straining under hands, locking |
| Flesh turning to marble | `chain.gd`, scene `close` | Nothing until the last beat | Stone settling, very quiet |
| Being caught by the sea; saying her name | `main.gd` `_on_caught`, `_say_her_name` | `signal`, `clue_bell` | Two warm, unmistakable accents |

Each night also needs its own score state. Today they use whatever the present was playing.

### 4c. The harbor floor, the flooded court and the ridge

Also new, also on borrowed cues.

| Moment | Where | Plays now | Needs |
| --- | --- | --- | --- |
| The sea stepping back | `low_road.gd`, scene `open` | `guardian_slam` | A long drain, then a strange quiet with the water wall behind it |
| Freeing a mooring | `low_road.gd` `_loose` | `sever` | A sunken chain letting go |
| Hull shoved, burned or turned to mist | `low_road.gd` `_gift_wreck` | The gift alone | Wood dragging, burning, or hushed |
| The harbor filling under the boat | `low_road.gd`, scene `close` | `guardian_slam` | The biggest rush of water in the game |
| The court flooding; wading in it | `court_tide.gd` | Nothing | Water arriving over stone, and wet footsteps |
| A waterspout | `spout.gd` | Nothing | A gurgle for one second, then a burst. Players dodge by it |
| An ambusher rising; a singer mending | `enemy.gd` `_rise`, `_sing` | `wraith_strike`; nothing | Earth breaking; a sung note that marks who to stop |
| A neighbor shouting from the ridge | `main.gd` `_hear_the_ridge` | `signal` | A distant crowd reaction. No recorded words without asking first |

## Priority 2

### 5. The two endings have no event sounds

Both opposite choices play the same `chains` clip and nothing else, apart from the lighthouse phrase when Thessa is freed. The clip is not positioned, either there or when her three chains break mid-fight.

| Freed: seconds into the scene | On screen | Now |
| --- | --- | --- |
| 0.8–2.5 | The chains tighten | Silent |
| 2.5 | They break | `chains` |
| 8.8–15.6 | The sea climbs the streets, crests, settles; barrels and crates float | Silent |
| 10.2 | The lighthouse answers | `signal` |

| Severed: seconds into the scene | On screen | Now |
| --- | --- | --- |
| 1.22 | The last chain is cut | `chains` |
| 2.4–9.0 | Thessa's farewell; she dissolves from 6.0 | Silent |
| 9.0–14.6 | A coral reef rises through the surface | Silent |

- Make breaking free and cutting down sound different. One is a release; the other is an execution.
- `after` starts on the first frame of either ending, under the chains. Consider holding silence until they break.
- Play `chains` with `emit_at` when Thessa's chains snap (`story_scene.gd:186`, `232`, `258`). Each chain's position is in `tethers.gd`.

### 6. The storm is silent

`scripts/nacre/mood.gd` runs the weather: `evening`, `storm`, `unbound`, `dawn`. It drives light, cloud, fog and wind strength (1.0, 2.0, 2.5, 0.55), but no sound. The storm arrives over 4.2 s as Thessa wakes and lasts for the whole fight.

- Add a wind bed whose level follows `wind`, plus distant thunder after `mood.flash()`. Delay the thunder slightly: the flash is far away.
- The visuals have wind and lightning but **no rain**, so do not record rain.
- `dawn` is the calmest state. Let the wind nearly vanish there.
- Keep it clear of the attack warnings, which must stay readable.

### 7. The village is silent

Villagers sweep, mend, haul, carry and walk with no sound at all. In a 12-second log of standing in the market, no effect played; only the beds did.

| Who and where | Clip | Cycle | Sound |
| --- | --- | --- | --- |
| Stavros, bakery step | `sweep` | 2.60 s | Broom on stone |
| Dimos, nets | `mend` | 4.00 s | Twine pulled through, a knot |
| Petra, quay beside the pier | `haul` | 3.20 s | Rope strain, wood |
| Irini's stall; boat builders after freeing Thessa | `tend` | 5.00 s | Fruit and baskets; **mallet and planks for the boat** |
| Daphne, Thea, Markos, Nikos | `jar_walk`, `basket_walk`, `crate_walk`, `lantern_walk` | 1.33 s | Slosh, wicker, wood, a lantern handle |
| Kyra | `staff_idle` | 5.00 s | Staff tap |
| Everyone walking or fleeing | `walk`, `run` | 1.33 s, 0.93 s | The existing step sets, quieter |
| Everyone startled | `cower` | 2.00 s | A gasp |

- **Hook:** `scripts/nacre/villagers.gd`. For each person, `node.clip`, `node.speed` and `node.position` say what is playing, how fast and where. Step length already matches the ground speed.
- **Restraint:** play only the nearest two or three people within about 12 m, at priority 0. Fourteen people would otherwise flood the pool of 16 players.
- **The refuge campfire** at (-11.2, -30.9) needs a crackling loop while the act is `leaving` or `hunt`. The refuge also gets 0.71 of the `temple` bed, though it is an open hillside.
- **The village empties** once Ione tells the truth. The work sounds should stop with it. That silence is worth hearing.

### 8. Combat rewards borrow other sounds

| Moment | Now | Hook |
| --- | --- | --- |
| Successful parry | `guardian_hit`, the sound of hitting Thessa | `hero.gd:478` |
| Parry attempt | Silent, so a mistimed one feels unanswered | `perform_parry()` |
| Perfect dodge, with 0.26 s of slowed time | Only the ordinary dodge | `impact` signal, kind `perfect` |
| Riposte | An ordinary sword hit | `impact` signal, strength 1.0 |
| Lock on and off | Silent | `toggle_lock()` |

The parry is the most rewarding input in the game, so give it the best new sound. Slowed time does not slow audio, so a perfect dodge needs its own effect.

## Priority 3

### 9. Enemies share one voice

- Lancers and cantors use the wraith's `inhale` and `lash`. A cantor is a singer, and its attack is called `hymn`, yet it never sings. A villager even says: *"If you hear humming on the north road, that's not me."* Make that true: a faint hum from living cantors would warn of them and reward listening.
- No enemy has footsteps, Thessa included. She is stone and nearly four metres tall.
- `scripts/enemy.gd:487` picks the cue family. Branch there on `kind`.

### 10. Music

- Phase two breaks three chains and turns the sky red, but `oath` carries on unchanged. An added layer or a stinger would mark it.
- `beacon`, the landing theme, still plays while the village evacuates. A sparser version would suit the `leaving` act.
- `after` serves both endings. The severed morning is grief; the freed one is people building a boat.

### 11. Villager voices: ask first

There are 75 remarks (926 words) and 3 startled shouts, shown as captions only. At the pace of the existing cast that is roughly 7 minutes of speech and 5–6 MB. Recording costs API usage and would need up to fourteen distinct voices, so **get the owner's decision before starting**.

If it goes ahead:

- `tools/voice/export_script.gd` reads the story, not `content/villagers.gd`; it needs extending.
- The `spoke` signal carries a name and a line, but no position. A voice in the street needs one.
- Do not send remarks through `set_dialogue_active()`. It would drop the music 9 dB for every passing comment.
- A cheaper middle step is a few wordless reactions: a gasp, a hum, a short laugh.

## Before you add a cue

- **Two checks expect exactly 59 clips:** `tests/sound_test.gd:29` and `tools/check_export.gd:24`. Update both with `content/sound_bank.gd`.
- **The pool is for one-shots.** Fire, wind, the wave and the bolt need looping players of their own. These must respect mute, pause, `reset_scene()` and `shutdown()`. The test runner fails a suite that leaks at exit.
- **Skipping a scene skips its remaining cues** but does not stop a sound already playing. A long flood sound needs an explicit stop.
- **Anything with z below -30 gets the sanctuary's stone reverb** (`soundscape.gd:261`). The campfire sits at -30.9, so exempt the refuge.
- **Point sources go quiet in danger.** `_update_spots` does not run during `undertow` or `oath`.
- **The original sessions are not on this machine:** `.build/sound/raw/` is absent and never committed. `foley.py` rebuilds every cue from them, so put new cues in a separate script unless you have the raw files.
- **Keep the download in mind.** The pack is 123 MB. All 59 effects together take 4.9 MB.
- **Never rely on sound alone.** Every attack must stay readable with the sound off.

## Who owns what

| Yours to change | Shared: small, local edits | Leave as is |
| --- | --- | --- |
| `soundscape.gd`, `sound_bank.gd`, `acoustics.gd`, `assets/sound/`, `tools/sound/`, sound tests, `SOUND.md` | `hero.gd`, `enemy.gd`, `undertow.gd`, `salt_bolt.gd`, `story_scene.gd`, `mood.gd`, `villagers.gd`, `main.gd` | Attack timings in `content/attacks.gd`, villager lines and positions, scene timings |

If a sound needs different timing, raise it rather than changing the numbers: animation, damage and ground markings share them.

Run `python3 tools/web.py test --full` and `python3 tools/web.py build`, then listen in a browser with headphones. Listen to both endings in full, one fight through phase two, and a slow walk from the pier to the market. As items land, move them into `SOUND.md` and delete them here.
