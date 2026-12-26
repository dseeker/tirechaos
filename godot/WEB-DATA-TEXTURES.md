# Exact shader data in Web exports

Photographic textures are intentionally resized to 1024px and encoded as
lossy WebP to stay under the 160 MiB browser PCK budget. **That rule cannot
apply to data encoded in RGB pixels.**

The sidewall livery mask atlas encodes 30 designs in 1024×64 rows
(1024×1920 total) with independent RGB masks for color/letters; the Everest
survey relief image encodes measured terrain/horizon properties in RGB.
Both are small enough to preserve. Their checked-in Godot import sidecars
must retain uncompressed/lossless data, original dimensions, no mipmap
cross-row bleeding, no color conversion and no automatic 3D compression.
Add any new exact packed data texture to `EXACT_DATA_TEXTURES` in
`tools/build_web.py`, with its validated sidecar; ordinary photographs
remain on the existing budget.

`tests/test_web_data_import.py` proves that staging preserves real source
PNG bytes, enforces policy and rejects missing sidecars. Every actual Web
export additionally runs `tests/web_exact_data_texture_qa.gd` on the
staged project after its real Godot editor import, comparing full decoded
RGBA8 buffers and dimensions to the staged source PNGs. The browser build
fails if any imported shader data changed. This does not substitute for
the existing real WebGL playtest and package-size gates.
