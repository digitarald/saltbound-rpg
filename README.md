# Saltbound · The Ninth Tide

A complete short action RPG for desktop browsers, built with **Godot 4.7.2 Standard and GDScript**. Create an adult demigod, investigate Nacre, live through the nights it would rather forget, prepare for a monster hunt, and choose between two endings. Name, pronouns, appearance, divine gift, friendship and romance are independent choices.

This is an unofficial Percy Jackson fan adventure. Chiron's letter, an Iris Message, camp beads and celestial bronze connect an original coastal mystery to Camp Half-Blood. All named relationship characters are adults. See [credits and licenses](docs/CREDITS.md).

Hear Thessa bargain with the village, meet the keeper of the sea’s records on the Low Road, and speak for yourself at the Council fire. The [AI-generated OpenAI cast](docs/VOICE_ACTING.md) performs all four chapters, the Council exchanges and 115 street lines. Come back after the hunt to hear what your neighbors remember. Both endings include a narrated account of what became of everyone.

During the battle, listen for familiar voices calling over the crowd on the ridge. Lia’s red mitten speaks for her. Toggle subtitles during voiced conversations with **T**, controller **Y** or **CC**. Choices stay visible.

Listen for the lighthouse answering the sea, a cantor humming up the road and the scrape of a chain sliding through your hands. Each of the three playable memories has its own [original score](docs/SOUND.md) made with OpenAI Sound. Balance voices, music, ambience and effects independently in Settings.

**[Play in your browser](https://digitarald.github.io/saltbound-rpg/)** · [Deployment status](https://github.com/digitarald/saltbound-rpg/actions/workflows/pages.yml)

## Start hacking

Install [Godot 4.7.2 Standard and its matching export templates](https://godotengine.org/download/archive/4.7.2-stable/), plus Python 3.8 or later. Open a terminal in this directory:

```sh
python3 tools/web.py dev
```

Open **http://127.0.0.1:8060**. The command exports and serves the actual browser game. It finds `godot`/`godot4` on PATH, the `GODOT` environment variable, or `/Applications/Godot.app`. No npm packages, native launcher, signing tools or backend are required.

If you downloaded the template archive rather than installing it in Godot:

```sh
python3 tools/web.py setup /path/to/Godot_v4.7.2-stable_export_templates.tpz
python3 tools/web.py doctor
```

Only two web templates are extracted into the ignored `.web-templates/` directory. They are build prerequisites, not source assets.

Import `project.godot` in Godot for the quickest edit/run loop. The editor uses the same Compatibility renderer as the browser. After an edit, run `python3 tools/web.py build` and refresh the browser; the preview server can stay running.

## Where to change things

| Want to change… | Start here |
| --- | --- |
| Dialogue, gifts, clues, lore or endings | `content/story.gd` |
| The three playable memories | `content/nights.gd`, `scripts/nights/` |
| The harbor floor | `content/low_road.gd`, `scripts/nights/low_road.gd` |
| Elders, neighbors and consequences | `content/council.gd` |
| Banter, chapter titles and death screens | `content/wit.gd` |
| Dialogue staging and facial animation | `scripts/dialogue_camera.gd`, `scripts/dialogue_performance.gd` |
| Casting, recording and playback | `tools/voice/export_script.gd`, `tools/voice/record.py`, `scripts/dialogue_voice.gd` |
| Chapter and Council performances | `tools/voice/chapters.py`, `tools/voice/conversations.py`, [recording guide](docs/VOICE_ACTING.md) |
| Music, ambience and effects | `content/sound_bank.gd`, `scripts/soundscape.gd`, `scripts/spatial_audio.gd`, `scripts/nacre/acoustics.gd`, `scripts/nacre/village_audio.gd` |
| Encounters, checkpoints or interaction locations | `content/island.gd` |
| Initial character or settings | `content/defaults.gd` |
| Keyboard, mouse or controller bindings | `content/controls.gd` |
| Movement, stamina, parry or lock-on | `scripts/hero.gd`, `scripts/action_timing.gd` |
| Enemy strikes: reach, timing, damage, parry or dodge | `content/attacks.gd` |
| Enemy behavior and telegraphs | `scripts/enemy.gd` |
| Story scenes and what the endings do to the harbor | `scripts/story_scene.gd`, `scripts/nacre/aftermath.gd` |
| Villagers: places, routines and lines | `content/villagers.gd`, `scripts/nacre/villagers.gd` |
| Camera orbit and collision | `scripts/camera_rig.gd` |
| Character appearance and animation blending | `scripts/character_visual.gd`, `scripts/character_motion.gd` |
| Scenery, architecture, vegetation and lighting | `scripts/world.gd`, `scripts/nacre/`, `assets/shaders/`, `tools/forge/`, [rendering guide](docs/RENDERING.md) |
| HUD, menus or creator | `scripts/interface.gd` |
| Browser loading page and fullscreen | `web/shell.html` |

The entry scene is `scenes/main.tscn`. Its director, `scripts/main.gd`, connects actors, world, UI and story. See [the extension guide](docs/DEVELOPMENT.md) for examples, stable IDs and asset preparation.

## Build, test, publish

```sh
python3 tools/web.py build       # Static site + .build/Saltbound-web.zip
python3 tools/web.py serve       # Preview the existing build
python3 tools/web.py test        # Web behavior, controls, adventure integration
python3 tools/web.py test --full # Also animation, focused fixes and all three routes
python3 tools/web.py source      # Source + verification, without caches/templates
```

GitHub Actions runs the complete checks and exports the game on pushes to `main` and pull requests. Successful `main` builds publish automatically to [GitHub Pages](https://digitarald.github.io/saltbound-rpg/); pull requests only validate. You can also run the workflow manually. The official Linux engine and templates are checksum-pinned in `.github/godot-release.json` and cached between runs. Update that file together with `.godot-version` for engine upgrades.

Publish the **contents** of `.build/web/` to a static HTTPS host. Keep `index.html` beside its `.js`, `.wasm`, `.pck` and worklet files with their exported names. This is a single-threaded WebGL 2/WebAssembly build. No cross-origin isolation headers, service worker or server application is required. `_headers` supplies optional cache/MIME headers for hosts that support that format. Deploy the complete folder together and enable HTTP compression at the host.

Do not double-click `index.html`; use HTTP(S). Test the final hosted URL too. Desktop keyboard/mouse and gamepad are the target; there are no touch controls. Browser audio starts after a user gesture. [Godot web deployment requirements](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).

## Play

| Action | Controls |
| --- | --- |
| Move / look | WASD or arrows / mouse or right stick |
| Sprint / walk | Shift or left-stick press / V |
| Strike / dodge | Left click, J or F / Space |
| Parry / lock on | X or G / T (flick the mouse to switch target) |
| Gift / ambrosia | R or right click / C |
| Interact / divine sight | E / Q |
| Journal / pause | Tab or I / Escape |
| Subtitles / replay speech / skip speech | T / R / X during conversations and endings |
| Fullscreen | Button in the lower right corner |

Click a gameplay choice or Return to the shore to capture the mouse. Escape pauses and releases capture. If the browser refuses capture, hold **Alt and move the mouse**, or drag with the **middle button**. Controller menus use A to select, B to return, and right-stick scrolling. Page Up/Down scrolls long text. [Player guide](docs/PLAYER_GUIDE.md).

Progress and settings live in this browser's storage for this website. They survive ordinary reloads, but clearing site data removes them; private browsing may not retain them. There is one adventure slot. Version-1 save data remains compatible; old desktop saves do not transfer automatically to another browser origin.

## Project boundaries

`content/` is editable game data; `scripts/` owns runtime behavior; `assets/` contains licensed resources; `web/` is the small browser shell; `tools/` is build-time only (`tools/forge/` generates the world's art); `tests/` holds checks. `.build/`, `.godot/` and `.web-templates/` are generated and ignored. Exports exclude tools, tests and docs. There is one rendering profile and one authored character implementation.

[Current verification](docs/WEB_VERIFICATION.md) records actual checks. Older app-era reviews are retained under `docs/history/`. Original code is [MIT licensed](LICENSE); third-party notices ship with the source. This project is not affiliated with or endorsed by Rick Riordan or the franchise's publishers.
