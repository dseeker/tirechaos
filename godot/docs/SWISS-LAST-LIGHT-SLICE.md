# Swiss Last Light geographic art replacement — native research vertical slice

This is **not the original Last Light project or its undisclosed individual
assets**. Its public repository at the inspected reference commit identifies
swisstopo and Poly Haven as source libraries but does not publish game shaders
or source scenery. This is a new bounded Swiss location using those official
providers directly, not a modified reference screenshot.

* Official 2022 SWISSIMAGE 10cm COG:
  `swissimage-dop10_2022_2784-1189_0.1_2056.tif`, 10000 x 10000.
* Official 2023 swissALTI3D 0.5m COG:
  `swissalti3d_2023_2784-1189_0.5_2056_5728.tif`, 2000 x 2000.
* ©swisstopo; [data terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices).
  Exact SHA-256, native geotransform, horizontal EPSG:2056, vertical EPSG:5728
  LN02 datum and derived data SHA in `assets/swiss_last_light/survey/swiss_last_light_survey.json`.
* Direct official source generation (no runtime download) uses
  `/usr/bin/python3 godot/tools/prepare_swiss_last_light_slice.py --cache /tmp/swiss-source --out godot/assets/swiss_last_light/survey`.
  Requires GDAL, NumPy and Pillow. Output is bounded 10cm native 256m-square
  photo crop, registered 50cm 1km-square photo tile, and 321x321 0.5m
  bilinearly source-sampled height lattice.
* The gameplay stage stays intact. The optional source mesh occupies exactly
  one 160m microtile `[50,39]` at local x3040..3200, z960..1120. Source posts
  occupy its interior, a 12m seam feather blends into exact previous 10m
  physical heights, and both query and Jolt shape use the exact same
  204,800-triangle mesh. Original data, physics parameters, stage route,
  camera control, scoring and progression otherwise unchanged. The source
  mesh is not silently activated in main/default/Web.
* `--swiss-last-light-surface` enables the source terrain with original art.
  `--swiss-last-light-slice` selects also the independent photo-driven
  art shader. Neither changes collider shape parameters or tire spec,
  uses invented relief noise, nor claims actual satellite photos are
  intrinsic albedo (they contain photographed illumination/canopy).
* Native only; generated source assets are intentionally absent in Web and
  default source use. If required verified source inputs are absent, fall back
  to existing stage. Same physical survey surface is used in matched native
  original-art and replacement-art captures, so differences are not falsely
  attributed to a shader when geometry changes.

Actual full asset model replacements and standalone environmental art scene
are independent lanes to integrate before final matched shots. No final
photoreal claim until genuine runtime renders and solver witnesses exist.

New candidate environment uses the official Poly Haven Hilly Terrain 01 Pure
Sky (CC0) original HDR source and measured solar lobe; intentional photographic
warm-side/backlight art direction at azimuth 120°, no claim of historical sun
position. New bounded foreground full original source fir tree and angular rock
mesh substitutions use existing physical tree/target transforms, mass, shape,
IDs and scoring. Source texture maps are actual Poly Haven forest ground and
rock face; near physical source and orthophoto use true spatial registration.
Distant survey ring is the previously independently verified actual 40m
Copernicus derived terrain, visual-only, selected only within explicit review
profile. Whole 2m national source archive is staged at build/QA time from its
pinned actual data, not downloaded by the game. Existing gameplay placements
are authored, not surveyed trees or individual buildings.

Visual acceptance: the imported reduced tree meshes were rejected by their
actual native source preview (thin/bare crowns). No rejected reduced tree
models are used. At most two full original firs and small full original pine
understory meshes replace selected existing tree art; existing mature conifer
geometry stays on the rest of the physical forest sites.
