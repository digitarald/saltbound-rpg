# Recording Saltbound

Saltbound ships with 92 AI-generated performances, totaling 11 minutes and 59
seconds across all routes. The six roles were recorded with OpenAI gpt-audio-1.5.
The web game plays the finished audio locally. The recording tools are only
needed when revising the script or directing a different performance.

## Performance direction

| Role | OpenAI voice | Delivery |
| --- | --- | --- |
| Narrator | cedar | Intimate, observant; light dry wit, restrained tension |
| Ione | marin | Warm and wry; guarded welcome gives way to freely offered trust |
| Thessa | sage | Human exhaustion beneath defiance; a lucid voice after the binding breaks |
| Mara | coral | Familiar humor over genuine concern; practical reassurance |
| Chiron's letter | ash | Patient, humane authority; an original interpretation |
| Oracle | ballad | Quiet, measured verse; possibility rather than pronouncement |

The game identifies these as **AI-generated voices** in its settings and conversation
controls. No actor's voice is cloned or imitated. The authored script remains the
source of truth. Subtitles default to on. Choices never wait for speech to finish.

The script export contains 41 scene variants, 92 reusable takes and
1,522 spoken words. It covers conversations, all three investigation clues, letters,
the Iris Message, the prophecy, affinity and relationship variants, and both endings.
Short exploration toasts and the field journal remain text.

## Workflow

Use the project-matched Godot executable and Python 3. Recording also needs ffmpeg.
The OpenAI credential belongs in the environment or the ignored `.env.local` file.
It is never included in a web export or source archive. Never put a key in GitHub
Actions, the web shell or Godot code: this is an offline asset-production step.

```sh
# Export and inspect casting. No network or API charges.
python3 tools/voice/record.py plan

# One audition only. Each invocation has an explicit take limit and no automatic retries.
python3 tools/voice/record.py record --actor ione --limit 1

# Audition the first take of each role when creating a new cast.
python3 tools/voice/record.py record --auditions --limit 6

# After listening to auditions, record up to the chosen number of remaining takes.
python3 tools/voice/record.py record --limit 100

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

Transcript agreement and signal checks are **not** a substitute for listening.
Audition each voice before batch recording. Review every scene for pronunciation,
performance consistency, pauses, word omissions and unnatural joins; then test
the browser after a user gesture. Do not label auditory QA passed until that review
has happened.

## Extending or revising the story

Edit `content/story.gd`, then export a new plan. The script exporter enumerates all
affinities and relevant relationship/quest states. Add new scene IDs to
`tools/voice/export_script.gd` and explicit casting rules to `record.py` when needed.
Quotes inside narration are kept separate from actual character dialogue: for
example, the Percy Jackson reference after Chiron's letter belongs to the narrator.

Recordings are keyed by canonical scene text; individual takes also include voice,
model and direction in their fingerprint. Editing a sentence invalidates its old
performance. Unrecorded or incomplete scenes fall back to written dialogue without
blocking a choice or reporting a resource-load error.

Player names remain personalized on screen. Spoken adaptations avoid a network
request for each name: Ione starts with their introduction, “And [name]?” becomes
“And listen.”, and the closing “[name]'s story” becomes “Your story.” Other words
stay verbatim. Player-entered names are never sent to OpenAI.

The director owns scene changes. `scripts/dialogue_voice.gd` owns playback, replay,
skip, pause and mute. It ducks the existing score and surf while speech is audible;
opening the journal pauses at the current position. No microphone, live dialogue
generation, account or server is used by players.

## In-game direction

The playback clock drives the highlighted paragraph and the arrival signal at
the lighthouse. Ione's jaw follows speech energy sampled from the final mix at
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
