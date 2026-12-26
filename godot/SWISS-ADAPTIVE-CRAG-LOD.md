# Optional measured Swiss cliff and ridge coarse-mesh refinement

Opt in: `--swiss-survey-crags`. No default renderer, world profile, physical terrain, collision, snow, ponds, dynamic detail streamer or difficulty changes. This is the real 10 m Swiss terrain's visual coarse tessellation, not a higher-resolution source or added geological noise.

The hosted Swiss aerial-color comparison showed stronger valley patterns but unchanged rounded snowy crowns. Existing terrain uses measured 2023 swissALTI3D 10 m derivative, 1025² posts, exact 10.24 km square. Distant visual chunks use 40 m fan cells in native (including native Compatibility), 80 m only on Web or explicit baseline-mature mode. A fan retains measured center/outer vertices but skips measured posts between them. The 2 m physical detail archive is separate: only 42/256 640 m chunks have source detail today; actual 2 m patches occupy at most a 3×3 160 m ring plus predictive tile, with 8 m border transition. All other near geometry remains actual 10 m posts.

## Source and fixed budget

`tools/analyze_swiss_crag_lod.py` reproduces the exact existing projected fan interpolation at every measured 10 m post within each 640 m chunk. Input SHA-256 must equal the already recorded actual source-post hash (25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b). No synthetic height or scaling. The fixed source-error rank spends smaller fan cells only on the top measured squared-error-saving chunks, independently of camera/player direction. Actual emitted mesh vertices still read existing world height source, including unchanged authored pond bathymetry. Across different LODs, the full 65 original 10 m perimeter posts are shared. Coarse chunks stay render-only; original physical chunk mesh and Jolt collision remain identical.

| Profile | Fan cells | Whole coarse triangles | RMS post error | Worst post error | Mean abs slope-angle error |
|---|---|---:|---:|---:|---:|
| Native fixed | 256×40 m | 311,296 | 1.397 m | 40.770 m | 2.342° |
| Native adaptive | 208×40 m, 48×20 m | 455,680 | 1.088 m | 21.802 m | 1.948° |
| Web fixed | 256×80 m | 122,880 | 3.072 m | 60.078 m | 3.837° |
| Web adaptive | 192×80 m, 48×40 m, 16×20 m | 218,112 | 2.257 m | 33.467 m | 3.233° |

Metrics use all 256×65² true tile-post samples; adjacent identical perimeter posts counted twice. They measure actual source geometry interpolation, not GPU frame rate, subjective visual acceptance or true 2 m map-wide geometry. Coarse triangles shown include all 256 meshes even where physical chunks hide coarse meshes. Opt-in pending actual native/Web performance and multi-view visual comparison.

## Reproduction and verification

- **©swisstopo**, existing SwissALTI3D 2023 source tiles, LV95/EPSG:2056 and LN02 orthometric meters; [swisstopo OGD terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices). Full source SHA and pinned source list in the Swiss elevation manifest.
- Generate from exact existing `swiss_10m_posts.f32` (produced by `prepare_swiss_open_dem.py`, or exported from actual Resource's `elevation_m` packed floats and checked against pinned raw digest).
- `/usr/bin/python3 godot/tools/analyze_swiss_crag_lod.py --posts /tmp/swiss_10m_posts.f32 --source-manifest godot/assets/elevation/swiss/swiss_manifest.json --manifest godot/assets/elevation/swiss/lod/crag_lod_manifest.json --gdscript godot/scripts/swiss/swiss_crag_lod_policy.gd`
- Actual direct Godot regression `godot --headless --path godot --script res://tests/swiss_adaptive_crag_lod_qa.gd`: real emitted 8/4/2-stride meshes, exact source vertex heights, real shared seams at every stride, actual independently built near meshes and actual Jolt rays.
- Actual matched view fixture `godot --path godot --script res://tests/swiss_adaptive_crag_lod_views.gd -- --v04-world-preview --capture-mode --swiss-photo-macro --capture-dir=/tmp/swiss-crag-views` on a real display. Retains physical ring near summit and views largest measured coarse approximation error sites from downhill oblique cameras. Tile keys (9,5), (1,9), (7,12), (3,14), (3,15), all measured source-post error hotspots. Photo macro, scene lighting, camera positions and FOV stay constant; only actual coarse mesh resolution changes.
- Future 2 m physical detail archive expansion is feasible from 144 pinned official native 2 m COGs (162,769,384 source bytes in original manifest). Existing 42 source-residual chunk files total 5,153,681 bytes; projected complete256 archive ~31.4 MB, actual size not yet measured. Distinct future work must preserve Web pilot budget, exact physical/visual meshes and streaming bounds. Do not equate this coarse mesh pass with source coverage expansion.
