# Landscape material sources

These three tileable PBR texture sets were downloaded from **Poly Haven's official API and download service**, with each asset's CC0 designation checked on its individual page. Original files are preserved without cropping, retouching or recompression. Verification date: 2026-12-05 (America/Los_Angeles).

| Directory | Intended use | Original asset / author | Physical tile | Included files |
| --- | --- | --- | --- | --- |
| `sparse_grass/` | Sparse coastal grass, soil beneath grass tufts | [Sparse Grass](https://polyhaven.com/a/sparse_grass), Amal Kumar | 2 × 2 m | `basecolor.jpg`, `normal_gl.jpg`, `roughness.jpg` |
| `rock_wall_02/` | Eroded coastal rock, weathered masonry and ruins | [Rock Wall 02](https://polyhaven.com/a/rock_wall_02), Rob Tuytel | 2 × 2 m | `basecolor.jpg`, `normal_gl.jpg`, `roughness.jpg` |
| `bark_brown_01/` | Tree trunks and large branches | [Bark Brown 01](https://polyhaven.com/a/bark_brown_01), Rob Tuytel | 1 × 1 m | `basecolor.jpg`, `normal_gl.jpg`, `roughness.jpg` |

All nine maps are **2048 × 2048**. Source images total **22,443,893 bytes**. `SOURCE_FILES.json` records every original download URL, official source MD5, verified byte count, and local SHA-256. `asset-register.csv` provides a per-file rights register.

## License

Each asset page identifies its texture as **CC0**. The [Poly Haven asset license](https://polyhaven.com/license) permits use, modification and redistribution, including in commercial projects, without mandatory attribution. Credits are retained here voluntarily. The applicable dedication is [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/), with [full legal code](https://creativecommons.org/publicdomain/zero/1.0/legalcode.en).

Poly Haven's [official API policy](https://polyhaven.com/our-api) permits API use, including commercial use. The bounded acquisition used three file-metadata requests and nine individual texture downloads; no website crawl, broad asset pack or runtime network dependency is included.

## Godot integration

- `basecolor.jpg`: color/diffuse map, sample as sRGB (`source_color` in custom shader samplers).
- `normal_gl.jpg`: tangent-space OpenGL **+Y** normal map; sample as linear data and use Godot's normal-map import mode. Do not invert the green channel.
- `roughness.jpg`: linear roughness data, white = rough, black = smooth. For StandardMaterial3D use the red channel.
- Enable texture repeat and mipmaps; use anisotropic mip filtering for grazing terrain views.
- Start with the physical tile scale above. Vary macro color/rotation across the landscape to reduce recognizable repetition. Keep grass mesh blades separate from the soil texture.
- No displacement maps or large source packs were included. Geometry, foliage and terrain blending are authored in the game.

## Verification

The downloaded MD5 hashes match the official API metadata for all nine files. Image dimensions were checked with macOS `sips`; the three base-color images were visually inspected for suitable coastal earth, weathered stone and fibrous bark detail. Native Godot 4.7.2 loaded all nine imported textures at 2048 × 2048 with mipmaps: **9/9 passed**. Evidence is in `outputs/evidence/material-import-report.json` and `outputs/evidence/material-load-console.log`; the overall editor import is recorded in `outputs/evidence/material-import-console.log`. In-scene lighting and tiling are reviewed separately in the world's rendered pass.
