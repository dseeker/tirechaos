# Montanaia geographic source-only pilot

Isolated optional desktop-only Dolomite candidate, exact functional base
bf374d6b330f4e8bd55d42351c2509459b29cf8f. Not production-ready.

Apply from a clean independent checkout:
1. Check hashes in `patches/expected-base.json`.
2. Run `git apply --check <archive>/patches/montanaia-integration-bf374d6.patch`,
   then apply only in the isolated checkout (patch paths include godot/).
3. Copy the package's new godot/ files into that checkout, preserving paths.
4. Import Godot 4.8 and use explicit `--dolomite-montanaia-pilot`. Default
   procedural or Schlern survey mode and browser exports remain unchanged.
5. Run source QA with `godot --headless --path godot --script
   res://tests/montanaia_pilot_source_qa.gd`; then integrated career, normal
   release/target/score, rendering, resource budget and export QA are required.

Measured actual source: 6,765,201 finite common 1 m posts; geographic grid
2.6 x 2.6 km; physical region 2.56 x 2.56 km with four 20 m exterior surveyed
aprons. 16x16 existing 160 m tiles. Launch local measured crown 2172.815 m,
17.004 degrees slope; lower refuge 1204.545 m. Separation 1798.657 m, elevation
loss 968.270 m. This is a true measured straight geographic transect, not a
measured tire trajectory. 360 degree headings are available, no compulsory
corridor, no forced movement. Refuge is an optional milestone, not score gate.
The existing score/hit/rest/out-of-map rules remain in the full stage.

Actual Godot4.8 lightweight source QA 11/11, executed using the new profile
and original existing radial/terrain-scale sources in a minimal project.
62 deterministic safe proposed target seats, 40 actual Jolt raycasts against
triangulated measured local mesh matched the sampled collision height within
0.176 mm. This is actual mesh/physics evidence, not an actual legal full-game
run/score. The stage bridge patch was dry-run applied to exact-base source
files and all four resulting file hashes matched. Full stage compilation,
shader rendering, normal career launch, scoring, trajectory, native frame
and performance are still pending. No new native screenshot or visual
acceptance, no full new game route claimed. Unknown imagery pixels have
zero confidence and fallback; no synthetic measured data.

Existing 1 m collision streamer and candidate 4 m matching source coarse
visual sampler; ~819,200 coarse triangles before streaming/skirts. Runtime
performance not measured. Exterior ends at actual 20 m apron: a real larger
geographic horizon is a separate task, not fake terrain. Optical maps reflect
genuine land surface hue/class cues, not surveyed geology class or depth.
Existing approved PBR assets supply physical material detail. 495 optically
proposed habitat seats are not 495 verified individual real trees.

Raw exact source archives:
- Original native DTM zip: libfile_fde3_f-5e3ba47edbd08191ba55f12580b9cf15_2fb4c53a91ec8191ac0fe20eb96c2f9d
- Registered modern WMS raw: libfile_fde3_f-f27f54cdfe7881919b42374a4e9b6ed8_2fb4c53a91ec8191ac0fe20eb96c2f9d
- Older actual fallback archive: libfile_fde3_f-dab72220d3848191b3f01ea8970bb36c_2fb4c53a91ec8191ac0fe20eb96c2f9d

## Source-only remote review branch

The remote source branch intentionally omits large generated measured binary
data, not the pinned hashes, source manifests, source provenance or runtime.
To install the exact prior archived assets:
`python godot/tools/install_montanaia_source.py --archive <path>/montanaia-authentic-pilot-source.tar.gz`.
The original raw asset archive was generated and preserved separately; without
it, the installer can download official pinned raw URLs, verify SHA256, and
recreate the exact package using compatible GDAL/Numpy/Pillow. It fails on
any source or derivative checksum mismatch rather than substituting data.
A missing optional binary leaves the pre-existing default terrain unchanged.
