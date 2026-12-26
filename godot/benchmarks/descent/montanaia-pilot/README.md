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

## Exterior and material refinement
Sources: original 1m regional DTM unchanged; wider actual 24x24km Copernicus
GLO30 DSM reprojected to 50m (231361 valid grid posts, elev 473.020–2625.025m);
same-extent actual FVG ortho WMS output 20m/pixel, 54.8824% coverage. Inferred
terrain-based pigment in unobserved external pixels. The render-only
200m edge transition matches original regional geography, then independent
actual DSM. Max boundary difference 233.612m on very steep ridges from
source resolution/datum/surface disparities; not a new measured surface.
Actual 2604 perimeter samples had zero displacement and exact normal parity;
far source parity zero error. No physics or terrain heights altered.
Stochastic continuous translated texture-lattice blend uses the existing
official Poly Haven original scans, same lattice offset for equivalent
albedo/normal/roughness UV, preserving correlated PBR sampling. Macro palette
is strongly optical-guided, with reduced baked color/cast on mineral slopes.
No false extrapolation of source photographic relief.

Archive installer exact:
`/usr/bin/python3 godot/tools/install_montanaia_source.py --archive <prior-source-archive> --horizon-archive <montanaia-geographic-horizon-raw.tar.gz>`.
Original raw archive Library libfile_fde3_f-ce55ebf85eb08191a30038cb9b74b03d_2fb4c53a91ec8191ac0fe20eb96c2f9d.
Actual full game rerun: parsed shot dictionary exactly equal to previous
real normal release (469.598797m path, 319.653015m drop, 1518 score,
12.513595Ns actual unique rigid impact, 29.741667s, 2.008333s supported
rest, zero stars), no engine ERROR in corrected headless trace.

Actual 960x540 native software Compatibility rerender, same two game
camera states/positions, plus separate geographic camera inspection.
Actual exterior 16 meshes, 172152 triangles, no colliders. Source
material tiling and absent horizon visibly improved; matte near limestone,
smooth steep faces, limited forest and distant texture blending remain.
No photoreal or physical GPU-performance acceptance. Temporary software
profile disabled physical light units exactly like previous render and
restored project settings. Existing GLES3 teardown reports two small
GL textures not freed on exit; no shader compilation error.
New native Library screenshot references:
- READY: libfile_fde3_f-e5dc3101095c819181d3ebed958f645b_2fb4c53a91ec8191ac0fe20eb96c2f9d
- motion: libfile_fde3_f-a246d2a34754819181915005b0c0a5e7_2fb4c53a91ec8191ac0fe20eb96c2f9d
- separate framing: libfile_fde3_f-af8f0d5f0fac81919becff3380b4bcb6_2fb4c53a91ec8191ac0fe20eb96c2f9d
