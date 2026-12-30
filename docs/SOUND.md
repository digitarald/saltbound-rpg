# The sound of Nacre

OpenAI Sound generated 17 original instrumental, ambience and effects recordings for this game. The finished sounds in `assets/sound/` ship in the web pack. Playback needs no credentials, audio service or Python libraries. The [voice cast](VOICE_ACTING.md) is a separate recording project.

## Listen through the story

| Moment | What changes |
| --- | --- |
| The landing | *Beacon* opens with plucked strings. The lighthouse plays the same three notes in time with its flashes. Reduced motion holds the light steady. |
| Following a trace | The sound of the port fades beneath the olives. The surf returns on the eastern trail. The clapper is gone, so the bell only rings when you inspect its trace. |
| A wraith closes in | *Undertow* enters. The pulse lingers for 3.5 seconds after you step out of danger. |
| The hunt | *Oath* takes over. Stone reflects the impacts. Listen for the short growl before a sweep and a chain catching before a slam. Both warnings follow the faster second phase. |
| New opponents and scenes | Lancers and cantors use the wraith cues. A parry rings like a hit on the Guardian. The chain catch warns of every strike that cannot be parried, and snapping chains reuse the severing sound. |
| Thessa kneels | Music fades out. Her first free words are heard against the open sea. |
| Your decision | The lighthouse answers or the chains sound. *After* carries the epilogue. |

## Change the mix

- Adjust the defaults in `content/defaults.gd`. The Settings sliders store linear levels. The dialogue player controls its own volume. While someone speaks, music drops 9 dB and the environment recedes more gently. The master limiter protects the combined output.
- Change cue trims in `content/sound_bank.gd`. Spatial cues specify the recording, trim in dB, priority and pitch variation. A step picks one of four different takes per surface without immediate repeats. The foot contact comes from the gait animation. Sword swings use the same countdown as the impact.
- Edit the surface and distance rules in `scripts/nacre/acoustics.gd`. Spatial sources include the ship, fountain, gulls, bell and sanctuary chains. Regional loops follow the hero, while point sources pan relative to the camera.
- Use `sound.emit_at(event, world_position)` for a world event and `sound.cue(event)` for a menu or story accent. The pool in `scripts/soundscape.gd` protects important warnings from footsteps and reserves separate players for navigation and the lighthouse.
- To replace a sound, use the existing filename and preserve loop settings. When adding a cue, update the bank and the inventory checks in `tests/sound_test.gd` and `tools/check_export.gd`. Run `python3 tools/web.py test --full` and `python3 tools/web.py build`.

## Recording and mastering

[Session briefs](../tools/sound/briefs.json) describe the direction and requested duration for each source. They are prompts, so a new performance will need its own timings. The original 48 kHz stereo WAV sessions stay outside version control under `.build/sound/raw/`. All edits can be made directly to the shipped files. Only remastering the original sessions requires the raw takes.

| Editor in `tools/sound/` | Input stems | Output |
| --- | --- | --- |
| `score.py` | beacon, undertow, oath, after | Four stereo Vorbis loops, 48 kHz, target −17.5 LUFS |
| `ambience.py` | harbor, surf, grove, temple | Four stereo Vorbis loops, 48 kHz, target −19 LUFS |
| `foley.py` | steps, motion, swings, shallows, blade, beasts, gifts, places, omens, plus the phrase from beacon | 59 mono WAV cues, 32 kHz, 16-bit PCM |

To repeat those edits, install NumPy, SciPy, SoundFile 0.13 or newer, pyloudnorm and FFmpeg. Run each editor with Python 3 from the repository root. Audition joins through a full cycle and check the result against speech, a three-hit combo and the transition out of the hunt.
