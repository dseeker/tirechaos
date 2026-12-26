# Actual source-derived Swiss forest bake

This is **CPU raster validation only**, not a rendered gameplay scene, Godot import check or release. The prior design draft is superseded for the completed source bake only; runtime still requires integration and image/physics/packaging verification.

The read-only recovered cloud workspace held the exact source meshes. The raster functions in `tools/bake_swiss_forest_views.py` were executed in memory (no local writes) against the original, pinned converted source files. SHA-256 matched both original source license manifests before use. Source albedo texture, COLOR_0 linear vertex color, source material factors and alpha cutoff were honored; original object-space normal maps were projected through the reconstructed UV tangent frame. Downsampled real-source normals are renormalized, and only near-cancelled/transparent texels are padded from their nearest non-cancelled source witness. No AI or synthetic silhouettes, no baked fake sunlight/color gain.

Each source has 32 actual orthographic views: eight azimuths at four elevations (0°, 28°, 55°, 78°). Actual albedo/alpha and object-normal PNGs are each 768×768 RGBA. PNG encode/decode round trip was byte-exact at array level, color and normal alpha masks identical, every view contains actual visible geometry and all high-alpha normals have 5th/95th percentile lengths within [0.985, 1.015]. Source shape and per-view statistics, hashes and license pointers in `assets/models/swiss_forest_view/SOURCE-VIEWS.json`.

| Source | LOD2 triangles | Actual source height | Actual alpha coverage incl. elevated views | Median per-view linear albedo luminance | Encoded PNG bytes |
|---|---:|---:|---:|---:|---:|
| Tevy Norway spruce (converted source SHA 8a26d403e38da133f835c466687a98adeafc7c8ef887e1640f92801c6b83335c) | 2520 | 20.2723m | 15.32–25.39% | .017111 | 544576 + 629104 |
| Tevy Scots pine (converted source SHA 9c53b0493b529f873f232e40e70e9a1668acb50be82ab1b8ff689fb0c24c40ab) | 1942 | 20.9503m | 7.03–11.62% | .040697 | 525624 + 537848 |

Total 2,237,152 PNG bytes (2,259,394 bytes including full manifest). Every GitHub blob SHA matched the independently computed Git object hash of the actual in-memory PNG bytes. Source scan files remain shared, no duplicate original models. Existing CC0 license, exact source URLs and provenance remain in the referenced original source manifests. The image assets are real source-raster impostor data maps, not native screenshots.

Godot `.import` settings staged as explicit lossless data/alpha mip profiles but still unverified in a writable editor import. The actual disk-writing baker entrypoint has not been run after the executor reset; identical raster functions were run in memory with the PNG format, source SHA/geometry/alpha/normal/size checks described above. Existing gameplay source and default appearance are not changed by this data-only commit.
