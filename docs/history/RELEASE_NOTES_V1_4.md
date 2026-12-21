# Saltbound 1.4 · Web

The browser is now the shipping target. Editor and export share one Compatibility renderer. A Python command builds and previews the static site, without JavaScript package dependencies or a backend.

Story, encounters, controls and defaults live under `content/`. Asset preparation lives under `tools/assets/`. The unused procedural character fallback and native Mac packaging are removed; the original sword is a standalone preparation asset. Gameplay, licensed character assets, authored clips and version-1 save keys remain compatible.

The shell adds click-to-start, loading progress, a recoverable error screen and fullscreen. Capture loss pauses play; Alt+mouse and middle-drag work when capture is refused. Browser-local storage is explained at launch.

Character fades use web-compatible material dithering, including eyes and weapon. Effects animate independent material alpha. Generated audio explicitly uses Stream playback. GPU texture compression reduces the payload while retaining source image dimensions.

See [current verification](WEB_VERIFICATION.md), [development guide](DEVELOPMENT.md), and [historical 1.3 notes](history/RELEASE_NOTES_V1_3.md).
