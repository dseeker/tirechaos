# Actual livery thumbnails

This directory only accepts native Godot PNG readbacks from `tests/tire_livery_thumbnail_views.gd` and `tools/bake_livery_thumbnails.py`. They render the same original physical tire mesh and runtime cosmetic material used in the live game, on a normalized display radius with consistent fixed orthographic camera. Physical size, mass and actual runtime geometry remain unchanged; card text displays true class dimensions. No painted/mockup tire images or artificially recolored stock renders.

If a real Custom asset is absent, the garage shows the genuine existing Stock image with an explicit **STOCK IMAGE • COLOR SWATCH** label and two small catalog palette chips. A stock image is never labeled an actual Custom render. Verified native PNGs are imported with Godot; use `native-livery-provenance.json` to record exact source SHA, renderer, physical-light-units and original SHA256. Design 1 is Custom, design 2 Elite. See `../../source_art/NOTICE.md` for source photo and HDR attribution; new livery printing is original procedural art, not a real-world brand.

Capture example (one native compact process, all classes for both new designs):

```sh
godot --path godot --rendering-method gl_compatibility --resolution 640x360 --fixed-fps 60 \
  --audio-driver Dummy --script res://tests/tire_livery_thumbnail_views.gd -- \
  --thumbnail-source=<exact-40-char-source-SHA> --capture-dir=/path/native-livery
python godot/tools/bake_livery_thumbnails.py /path/native-livery \
  --source-sha <same-SHA> --design 1 --design 2 --require-all \
  --out godot/assets/career_tires/garage/livery
```

## Installed first actual native candidate

The 30 exact native Forward+ captures from source `2602c54b080077952d591376d1966f46db0e0761`, workflow 52138376598, are now present as interim card art; every PNG is hash-verified against `native-livery-provenance.json`. The correct physical exposure was chosen from three actual source HDR brackets, not postprocessing. The current stock and Custom/Elite labels use these genuine images. Original safety fallback remains for a genuinely absent asset. No progression, eligibility, physical fitting or tire dimensions changed.

Combined V7 source render `c594929bd814cd960112b9b9d1af5214c0c268d9` updates just the five changed classes (ten livery images; five stock images live in the parent directory). Twenty other livery images retain exact previous source capture hashes. The mixed per-image source SHA is in `native-livery-provenance.json`, and the entire 45-card proof in `../combined-card-provenance.json`.
