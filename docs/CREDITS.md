# Credits and asset provenance

## Original project

Saltbound: The Ninth Tide was created for this session with Codex: original game design, GDScript implementation, story, dialogue, characters, procedural scenery, original prototype character models, shaders, interface composition, icon artwork, animation integration, generated music, and sound effects.

The local setting of Nacre, playable hero, Ione, Thessa, Mara, mystery, dialogue, prophecy, and endings are original to this game. This is an unofficial fan adventure in the Percy Jackson universe: Camp Half-Blood, Chiron, Percy Jackson, the Mist, celestial bronze, Iris Messages, and related lore reference Rick Riordan’s books. No novel passages, official illustrations, logos, music, models, or film assets are included. There is no affiliation or endorsement. Franchise references remain with their respective owners; the project MIT license covers its original code and material, not rights to those existing properties. See LORE.md for source attribution.

The original project is distributed under the MIT license in the root **LICENSE** file. Third-party components below retain their own licenses.

## Engine

**Godot Engine 4.7.2** — Godot contributors. [Official project](https://godotengine.org/) · [License and acknowledgments](https://godotengine.org/license/) · [Source](https://github.com/godotengine/godot)

Godot is licensed under MIT. The web build uses the official matching single-threaded export template. Godot's included third-party libraries retain their respective licenses and notices. The static site includes these acknowledgments, engine notices, font licenses and asset notices in `credits.txt`.

## Typography

| Bundled files | Attribution | License |
| --- | --- | --- |
| Inter-Regular.ttf, Inter-Medium.ttf | The Inter Project Authors; Inter by Rasmus Andersson | SIL Open Font License 1.1 |
| ZillaSlab-Regular.ttf | The Mozilla Foundation; designed by Typotheque | SIL Open Font License 1.1 |

Font files were copied from fonts available on the local development machine. They were not edited. Copyright notices and the complete SIL Open Font License are included in **assets/fonts/OFL.txt**.

Authoritative upstream sources:

- [Inter project](https://rsms.me/inter/) and [Inter license](https://github.com/rsms/inter/blob/master/LICENSE.txt).
- [Mozilla Zilla Slab](https://github.com/mozilla/zilla-slab) and [Zilla Slab license](https://github.com/mozilla/zilla-slab/blob/master/LICENSE).
- [Official SIL Open Font License text](https://openfontlicense.org/open-font-license-official-text/).

## Audio and imagery

All game music and sound effects are synthesized by **scripts/soundscape.gd**. The soundscape includes an original pentatonic bell-and-pad motif, filtered-noise surf, a tension pulse, and gameplay effects. No recordings, commercial soundtracks, voice clones, or purchased audio assets are used.

The sanctuary mosaic was generated for this project from an original art brief; see ART_ASSET.md for provenance. The revised hero and Ione use authored Quaternius skinned models and animation clips. Their source records and included license notices are in assets/characters/. Original scenery and effects are constructed in code; terrain, stone and bark use Poly Haven PBR textures. No generated browser screenshots are distributed as game assets.

## Landscape materials

Three 2K texture sets by Poly Haven: Sparse Grass (Amal Kumar), Rock Wall 02 and Bark Brown 01 (Rob Tuytel). All nine included maps are CC0 1.0 Universal. Per-file source URLs, checksums, physical scales and license links are recorded in **assets/materials/SOURCES.md** and **SOURCE_FILES.json**.

## Characters and animation

Quaternius Universal Base Characters, Modular Character Outfits — Fantasy and Universal Animation Library provide the authored humanoid rigs, Ranger clothing, hairstyles and animation clips. Only the free Standard asset files are used; the included CC0 notices and exact source records are retained with the bundled character scenes. Retargeting, material customization and playback integration are original project code.

## Browser storage

The browser downloads the game from its static host. Gameplay requires no account, telemetry endpoint, server API, paid asset subscription or API key. Saves and settings remain in local browser storage for that origin. There is no offline service worker.
