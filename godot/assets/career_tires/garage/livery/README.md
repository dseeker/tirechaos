# Actual livery thumbnails

This directory only accepts native Godot PNG readbacks from `tests/tire_livery_thumbnail_views.gd` and `tools/bake_livery_thumbnails.py`. They render the same original physical tire mesh and runtime cosmetic material used in the live game, on a normalized display radius with consistent fixed orthographic camera. Physical size, mass and actual runtime geometry remain unchanged; card text displays true class dimensions. No painted/mockup tire images or artificially recolored stock renders.

Until real Custom assets have been rendered and verified, the garage shows the genuine existing Stock image with an explicit **STOCK IMAGE • COLOR SWATCH** label and two small catalog palette chips. A stock image is never labeled an actual Custom render. Once native PNGs are verified and baked, import them with Godot and use `native-livery-provenance.json` to record exact source SHA, renderer, physical-light-units and original SHA256. Design 1 is Custom, design 2 Elite. Keep real source notices in original asset notices; new livery printing is original procedural art, not a real-world brand.

Capture example (one native compact process, all classes for both new designs):

```sh
godot --path godot --rendering-method gl_compatibility --resolution 640x360 --fixed-fps 60 \
  --audio-driver Dummy --script res://tests/tire_livery_thumbnail_views.gd -- \
  --thumbnail-source=<exact-40-char-source-SHA> --capture-dir=/path/native-livery
python godot/tools/bake_livery_thumbnails.py /path/native-livery \
  --source-sha <same-SHA> --design 1 --design 2 --require-all \
  --out godot/assets/career_tires/garage/livery
```
