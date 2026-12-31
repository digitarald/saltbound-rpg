# Recording Saltbound

Saltbound ships 478 AI-generated takes across 367 script entries. OpenAI
gpt-audio-1.5 performs 24 roles using ten shared voice presets. The web game
plays the finished audio locally. Use the recording tools to revise the script
or direct a new performance.

| Script | Entries | MP3 takes |
| --- | ---: | ---: |
| Main story, clues, letters, prophecy and both endings | 41 | 92 |
| Street remarks and alarms | 115 | 115 |
| Three playable memories, the Low Road, Council exchanges, ridge calls and epilogues | 211 | 271 |

## Performance direction

| Role | OpenAI voice | Delivery |
| --- | --- | --- |
| Narrator | cedar | Intimate, observant, with light dry wit and restrained tension |
| Hero | verse | Quick, candid and thinking on their feet |
| Ione | marin | A guarded welcome that gives way to trust |
| Thessa | sage | Wry under pressure on the pier, exhausted in the court and lucid after the binding breaks |
| Mara | coral | Familiar humor over genuine concern |
| Chiron's letter | ash | Patient, humane authority |
| Oracle | ballad | Quiet, measured verse |
| Psamathe | alloy | Brisk and precise about procedure, with an unexpected fondness for the hero |
| Drowned watchman | echo | Gravelly and puzzled after centuries asleep |
| Drowned chorister | shimmer | Delighted by a visitor’s mistake |

The game identifies these as **AI-generated voices** in its settings and conversation
controls. No actor's voice is cloned or imitated. The authored script remains the
source of truth. Subtitles default to on. Choices never wait for speech to finish.

The same hero voice performs all three divine gifts, independent of appearance
or pronouns. The narrator carries the action between speakers. On the Low Road,
Psamathe reads the register and the narrator describes the signatures. Back at
the fire, each neighbor keeps their street voice. The hero speaks the quoted
reply you select, including when a conversation goes poorly.

After either ending, **What became of everyone** plays a sequence of narrated
paragraphs. The game selects them from the neighbors you persuaded and the
elders’ fate. It checks the whole sequence before starting playback so a missing
paragraph keeps the text visible. Choices, exploration notices and journal
entries remain readable with subtitles off.

During battle, six voices can carry over the wordless crowd on the ridge.
Petra, Thea, Yanni, Dimos and Orestis call out to Thessa. Kyra shouts to
Leandros as they pull together. Lia’s red mitten is a silent gesture.

## Street voices

Fourteen villagers and Thessa share 115 street lines, including three alarm
calls. Each role has direction for the current act. The same character can
sound different after the hunt because of what the player did at the refuge.

| Voice | Roles |
| --- | --- |
| echo | Dimos, a fisherman with a dry sense of humor |
| marin | Petra, calling over her shoulder from the quay |
| verse | Markos, a porter ready with a joke |
| ash | Yanni, an impulsive deckhand, and Leandros, a formal councillor |
| coral | Irini, a generous market trader, and Lia, the youngest villager |
| alloy | Eleni, a parent speaking in confidence |
| sage | Thea, a brisk sailor, Kyra, a stern elder, and Thessa on her first morning free |
| ballad | Stavros, a gruff baker |
| shimmer | Daphne, a water carrier catching her breath |
| cedar | Nikos, a wary lamplighter, and Orestis, a weary smith |

Markos, Petra and Yanni provide the alarm calls. Lia and Thessa gasp when startled.
Thessa keeps her story voice in town, without the echoes of the marble court.
Street speech follows its speaker in 3D and shares the voice slider and
subtitle preference. The market keeps its music level while people speak.
Conversation takes precedence. Pause and journal hold the speaker,
the current line and its caption together. Muting restores readable text.

## Workflow

Use the project-matched Godot executable and Python 3. Recording also needs ffmpeg.
The OpenAI credential belongs in the environment or the ignored `.env.local` file.
It is never included in a web export or source archive. Never put a key in GitHub
Actions, the web shell or Godot code. Only the local recording tool needs it.

```sh
# Export and inspect casting. No network or API charges.
python3 tools/voice/record.py plan

# One audition only. Each invocation has an explicit take limit and no automatic retries.
python3 tools/voice/record.py record --actor ione --limit 1

# Audition all 15 street speakers, including Thessa, when creating a new cast.
python3 tools/voice/record.py record --village --auditions --limit 15

# Record at most five missing street takes after reviewing the auditions.
python3 tools/voice/record.py record --village --limit 5

# Audition one missing hero line from the chapters or Council.
python3 tools/voice/record.py record --chapters --actor hero --limit 1

# Record up to five missing chapter, Council, ridge or epilogue takes.
python3 tools/voice/record.py record --chapters --limit 5

# Verify complete coverage, script/transcript agreement and file integrity.
python3 tools/voice/record.py check
python3 tools/web.py test --full
python3 tools/web.py build
```

`record` uses OpenAI's **gpt-audio-1.5** through Chat Completions audio output. This
keeps the recording tool independent of the retiring `/audio/speech` endpoint.
See [OpenAI's audio guide](https://developers.openai.com/api/docs/guides/audio-chat-completions)
and [model details](https://developers.openai.com/api/docs/models/gpt-audio-1.5).
Recording incurs API usage. Planning, tests, gameplay and deployment do not call OpenAI.

Raw WAV auditions, transcripts and usage metadata stay in `.build/voice/takes/`.
Only normalized mono MP3s, a complete-scene manifest and per-take source records
belong in `assets/voice/`. Existing valid takes are reused, including after a fresh
clone. The tool rejects added/missing spoken words, truncated responses, silence
and heavy clipping. It never retries a charged request automatically. Mismatched
transcripts and their audio stay in `.build/voice/rejected/`. A verified raw
response is cached before mastering so a local encoder failure can be recovered
without charging for the line again.

Audition each voice before batch recording. A transcript can match even when a
speaker mispronounces a name. Listen for dropped words, shifts in accent,
unnatural pauses and abrupt joins, then test the browser after a user gesture.

## Extending or revising the story

Edit the script in `content/` and export a new plan. Use `story.gd` for the
main story, `nights.gd` for the memories, `low_road.gd` for the harbor floor,
`council.gd` for the fire and epilogues, and `villagers.gd` for street routines.
`tools/voice/export_script.gd` follows each gift, evidence route, group of
supporters and elders’ decision through both endings. Add new scene IDs there.

`tools/voice/chapters.py` assigns voices and directs individual beats.
For a question or Council exchange, put speakers in the order of their quoted
turns in `tools/voice/conversations.py`. The narrator reads the words between
them. A mismatch between the quote count and the cast stops planning. Keep action
choices in plain text and wrap spoken choices in curly double quotes.

Use `--chapters` for the exchange at the fire, including the selected reply
and its immediate consequence, and for calls from the ridge during battle.
Use `--village` for a later street recollection.
Each flag restricts recording to its own group. Planning and checking always
cover the full cast.

The authored scene text determines the playback key. Each take also includes
the voice, model, direction and optional `reading` field in its fingerprint.
Use `reading` for pronunciation only. For example, a take can request
“Eye-oh-nee” while captions and playback cues keep “Ione”. The transcript
must match the words in either the authored text or that take’s explicit
reading. Editing a sentence invalidates its old performance. Unrecorded or
incomplete scenes fall back to written dialogue without blocking a choice.

Player names remain personalized on screen. Ione starts with their
introduction, “And [name]?” becomes
“And listen.”, and the closing “[name]'s story” becomes “Your story.” Other words
stay verbatim. Player-entered names are never sent to OpenAI.

The director owns scene changes. `scripts/dialogue_voice.gd` owns playback, replay,
skip, pause and mute. It ducks the existing score and surf while speech is audible.
Opening the journal pauses at the current position. No microphone, live dialogue
generation, account or server is used by players.

## In-game direction

The playback clock drives the highlighted paragraph and lighthouse signal
during the conversation after landing. Ione's jaw follows speech energy sampled from the final mix at
50 Hz. The rig adds gaze shifts, blinks, expression and hand gestures. It does
not attempt to identify individual phonemes. With speech unavailable, the camera
keeps the performance readable at a steady pace. Reduced motion holds shots still.

Press T or controller Y, or click CC to toggle subtitles. The preference
persists across scenes and reloads. Muting, skipping or missing speech restores
the text without overriding the saved preference.
When a take is playing, R or LB replays the scene and X or RB stops speech.
Scrolling the transcript by hand suspends automatic following until replay.
The journal pauses the current line and restores it on return. Leaving a scene
clears the queue, including when closing the final conversation at dawn.
