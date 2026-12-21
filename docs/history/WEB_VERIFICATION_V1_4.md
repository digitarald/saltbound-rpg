# Web verification · 1.4

Verified December 16, 2026 with Godot 4.7.2 stable, its matching official single-threaded web template, and the embedded Chromium browser. This is the current web baseline; app-era reviews in `history/` describe older releases.

## Automated gameplay checks

`python3 tools/web.py test --full` completed successfully: **821 passed, 0 failed**. These are headless engine checks, not 821 browser interactions.

| Suite | Passed |
| --- | ---: |
| Adventure integration | 119 |
| Controls and camera | 57 |
| Animation regression | 220 |
| Tide, Ember and Veil routes | 120 |
| Focused control fixes | 32 |
| Focused combat fixes | 81 |
| Story/save fixes | 41 |
| Save isolation smoke | 3 |
| World fixes | 43 |
| Interface/layout fixes | 91 |
| New web behavior contract | 14 |

The new web contract covers the common renderer/audio configuration, shared defaults without mutation, stable encounter IDs and restored defeats, camera fades across all character surfaces, fade isolation between character instances, sword color preservation, and effect alpha fading without shared-material interference. The combat suite now checks shader opacity instead of the unsupported desktop geometry-transparency property.

Test fixtures and reports are isolated under `.build/test-results/`. The source archive includes JSON reports under `verification/`, without save/settings fixtures. Runtime test logs contained no engine errors. Import/export reported sandbox-denied writes to optional editor help/settings caches outside the project; actual import, script, export and pack checks succeeded. The workflow tolerates only those optional-cache messages and fails other engine errors.

## Rendered browser checks

The actual exported WebAssembly game was served over HTTP and interacted with through browser controls. Verified loading and title, character creation with a chosen name/appearance, arrival dialogue, movement, repeated attack input, pause/resume, journal open/close, the Tide gift's pose and expanding effect, and entering/exiting fullscreen. A saved character named Web Rowan remained available through Continue after a page reload; the restored hero and location were visible.

The embedded Chromium host refused pointer lock and reported its own `UnknownError`. The game displayed its capture fallback; Alt plus mouse movement visibly rotated the camera. Unrestricted mouse capture, middle-button dragging on physical hardware, and pointer-lock release behavior therefore remain manual checks in a normal browser. Escape still paused correctly. Final gameplay console inspection found no new Godot material/shader errors; the remaining errors were the host's pointer-lock failures.

Earlier browser inspection exposed invalid material references while replacing whole-mesh overrides. The final adapter retains source materials and replaces the existing override at its actual level, rather than clearing it mid-render. The corrected build was re-exported, rendered and rechecked. Skin, clothing, hair, eyes and sword now share the web-compatible fade path.

## Export and delivery

The release export contains an HTML shell, JavaScript, WebAssembly, resource pack, audio worklets, icons, optional static-host headers and readable credits/licenses. The ZIP passed CRC validation. HTTP checks returned 200 for the shell, JavaScript, WebAssembly and credits, with the correct MIME types; unknown paths returned 404. Export placeholders were resolved.

`tools/check_export.gd` loaded the actual exported pack from an isolated directory, created the title scene and actors, found the story module and confirmed that tests, tools, docs and web-shell source directories were excluded. This check now runs on every build.

The static files total approximately **115.5 MB uncompressed**; the distribution ZIP is approximately **62.0 MB**. The resource pack is approximately 75.5 MB. GPU-compressed imports preserve source image dimensions. Enable HTTP compression at the publishing host; ZIP size is not a browser network-transfer measurement.

No public deployment was created. Publish all files in `.build/web/` together to an HTTPS static host, then check that actual URL. Saves belong to the browser profile and site origin. Old desktop saves are not automatically migrated.

## Remaining manual coverage

Safari and Firefox, physical controllers, audio balance/latency, low-end GPUs, long-session memory behavior, and hosted cross-browser save persistence were not verified. No frame-rate or minimum-hardware claim is made. Mobile/touch play and offline installation are outside the current desktop-browser target.
