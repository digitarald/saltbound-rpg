# The sound of Nacre

Saltbound ships nine pieces of music, five stereo environments, seven spatial loops and 125 short cues. OpenAI Sound generated 40 original recordings for these edits. The [voice cast](VOICE_ACTING.md) has its own recording workflow. Everything plays locally from the web pack.

## Listen through the story

| Moment | What to listen for |
| --- | --- |
| Arrival | *Beacon* opens with plucked strings. A hull creaks beside the pier. The hero’s steps change from wood to stone as the camera follows the walk. Three notes answer the lighthouse flashes. |
| The market | The three nearest active villagers within 12 m carry the scene. Listen for a broom, a staff tap, twine drawing through a net, ropes under tension, baskets and the different loads people carry. The bell has lost its clapper and rings only when you investigate its trace. |
| The road | The harbor gives way to olives. A hum locates living cantors before they sing. Their bolts change pitch and direction on a parry and burst on impact. Lancers have a metallic thrust. Each enemy has footsteps. *Undertow* lingers for 3.5 seconds after danger passes. |
| The first night | *Breakwater* plays under the pressure of the sea wall. A rush builds for 1.7 seconds before each surge. Listen for the wet snap when the net parts. |
| The second night | *Promise* leaves room for three full bell strikes. The oath flash leads the thunder by one second. Removing the clapper cuts the music and weather to silence. |
| The ninth night | *Bonds* follows the gathering. Each chain scrapes, strains under your hands and locks at the limb it reaches. Loose grit settles as Thessa turns to stone. |
| The Low Road | The harbor drains down to a distant wall of water. Footsteps sound on bare sand under the pier. Each gift moves the wreck differently. Each mooring sounds where you free it. The score waits for the crew to wake. The biggest rush follows the boat home. |
| Evacuation | The work stops. *Depart* leaves room for running feet and voices. The refuge fire crackles on the open hillside, outside the sanctuary’s stone reflections. |
| The hunt | *Oath* enters. Wind follows the sky from evening to storm and eases under attack warnings. Thunder follows lightning by 0.78 seconds. Three chain snaps and a horn mark the second phase. |
| The flooded court | The floor fills under the broken chains. Listen for the splash under each foot, the gurgle under each waterspout and the distant wordless crowd. A soft answer marks Lia’s mitten. The water drains when Thessa yields. |
| Thessa kneels | The music falls away. The decision rests against open water. Hold the score until the last chain breaks. |
| Release | The chain stretches, then breaks at 2.5 seconds. Water surges at 8.8 seconds, the camera cuts at 9 and the lighthouse answers at 10.2. *After* carries the new morning. Steps splash through the flooded square as mallets strike the boat’s ribs. The pier still sounds wooden. |
| Severance | One sharp cut at 1.22 seconds gives way to *Lament*. Thessa dissolves from 6 seconds, coral breaks the surface at 9 and the camera cuts at 9.2. The streets stay dry. |

## Combat by ear

Thessa growls before a parryable strike. The second sweep gets a short grunt. A chain signals a dodge. A slam ends in a stone impact. The wave adds a drawing-back sound and a rush that follows the nearest part of the crest. Dodge as it arrives. Warnings fit the actual windup, including the wraith’s quick backhand. The ground markings remain sufficient to play with sound off.

Each waterspout gives a full second of warning at its own position. Damage belongs to each burst, so getting clear of all three circles avoids the entire attack. The captain’s backhand follows the short windup. A shield rings on a blocked hit. A singer gives one distinct note when her hymn restores health, even if several allies recover together.

Lock, release, raising the guard, catching a strike, perfect dodge and riposte have separate sounds. The parry layers a bright bronze contact with a ringing tail. The perfect dodge has its own brief reverse swell because slow motion leaves audio playback at normal speed.

## Chapter voices, street voices and captions

Listen to how Thessa’s voice changes across the three memories. On the Low Road, Psamathe reads the register herself. At the Council fire, the hero speaks the quoted reply you choose, then the neighbor answers. The narrator carries the action between speakers. Both endings assemble the spoken epilogue paragraph by paragraph from your decisions.

The street cast has 115 recordings. A resident’s next reply changes when you change their mind. Automatic greetings wait for the current exchange to finish. During the hunt, listen for six possible calls from the ridge over the wordless crowd. Five neighbors can call to Thessa, and Kyra can shout to Leandros as they haul on the chain. Lia’s silent gesture gets a soft answer from the court.

Voice acting, voice volume and subtitles apply to street speech as well as conversations. Muting, skipping or missing a recording restores its words. The web player runs the Godot mixer with an 80 ms output buffer to give brief rendering stalls more headroom.

## Change the mix

- Set defaults in `content/defaults.gd`. Sliders store linear levels. A story performance ducks music by 9 dB and lowers ambience more gently. Passing remarks leave the score alone and trim nearby work by 3.5 dB. The master limiter protects the combined output.
- Edit trims, priorities, variant counts and pitch ranges in `content/sound_bank.gd`. A footfall picks one of four takes for its surface without immediate repeats. `scripts/nacre/village_audio.gd` reads the same animation clocks as the villagers.
- Edit surfaces and distance rules in `scripts/nacre/acoustics.gd`. The current water level drives both wet steps and stronger street surf, including after loading a save. Regional loops follow the hero during play and the camera during scenes and endings. The usual 1.5-second transition shortens to 0.38 seconds for cuts.
- Use `sound.emit_at(event, world_position)` for short world events and `sound.cue(event)` for menu or story accents. The 16 positional players in `scripts/soundscape.gd` protect warnings from footsteps. Scene changes cancel outstanding scene cues, including the long surge and reef sounds.
- Use `sound.follow(owner, key, position, gain)` and `sound.unfollow(owner)` for moving sources. `scripts/spatial_audio.gd` manages the wall, chains, crest, bolts, cantors, fire and one moving street voice separately. Releasing an owner, changing scenes and shutting down the game reclaim the players. Pause and journal hold the action and the speaker together.
- Preserve loop import settings when replacing a file. For additions, update the inventory in `tests/sound_test.gd` and `tools/check_export.gd`. Run `python3 tools/web.py test --full` and `python3 tools/web.py build`. The sound, acoustics, night, shore, village and combat suites cover routing, state transitions, physical contacts, skipping, loading and cleanup.

## Recording and mastering

The recording briefs cover [the island](../tools/sound/briefs.json), [the hunt and both mornings](../tools/sound/tides.json) and [the nights and Low Road](../tools/sound/nights.json). New takes need new edit points. Raw WAVs stay outside version control under `.build/sound/raw/`. The shipped files can be edited directly.

| Editor in `tools/sound/` | Sources | Output |
| --- | --- | --- |
| `score.py` | beacon, undertow, oath, after | Four stereo Vorbis loops at 48 kHz, target −17.5 LUFS |
| `ambience.py` | harbor, surf, grove, temple | Four stereo Vorbis loops at 48 kHz, target −19 LUFS |
| `foley.py` | Nine effects sessions and the lighthouse phrase from beacon | 59 mono WAV cues at 32 kHz, 16-bit PCM |
| `tides.py` | 15 new sessions and selected shipped cues from the first pass | 41 more mono WAVs, two scores, wind and four mono Vorbis loops |
| `nights.py` | Eight new sessions and selected shipped cues | 25 more mono WAVs, three scores and three mono Vorbis loops |

To repeat the edits, install NumPy, SciPy, SoundFile 0.13 or newer, pyloudnorm and FFmpeg. Run the relevant editor with Python 3 from the repository root. Each later pass uses its own raw sessions and the committed cues from earlier passes. Listen across each loop join, then play the walk from pier to market, the hunt through phase two and both complete endings. Check once with subtitles off and once with voices muted.
