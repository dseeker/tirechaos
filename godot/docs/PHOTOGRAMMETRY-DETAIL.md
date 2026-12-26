# Photographic detail pilot (Last Light asset lesson)

The [Last Light workflow](https://github.com/mromidev/opus-5.6-workflow)
credits actual geographic data, substantial real assets and a review-first
art process. It does not publish an Unreal project or shader code; the
licensed assets are external. This is a Godot-native extension of Tire
Chaos's existing Poly Haven asset library, with actual source art and physics
rather than an engine swap.

## Source and runtime design

- Five new authentic CC0 source assets, 13 variants: Rock 09, a seven-piece
  Rock Moss Set 02, Tree Stump 01, three Dry Branches Medium 01 shapes and
  Dead Tree Trunk. See [pinned source manifest](../assets/models/photogrammetry_detail/SOURCE-MANIFEST.json)
  for provider authors, public source URLs, size/MD5, original mesh dimensions,
  actual simplification counts and derived GLB SHA-256.
- Actual Blender 4.3.2 triangles and source UVs; two deliberate LODs, real
  geometry aligned to its original base and metric dimensions. Imported thin
  branch LODs are corrected to the measured near bounds if Godot removes tiny
  degenerate border triangles (observed up to 1.24mm, no invented geometry).
- The original source 1K color, tangent-space GL normal and roughness/ARM JPEG
  bytes are embedded once per GLB. The optional red AO channel uses the
  provider's real ARM map; no generated detail, no baked fake shadow in albedo.
  Godot's tested Basis Universal embedded-image import gives an efficient
  scene resource and doesn't create duplicate tracked JPEGs. Imported PBR stays
  on the mesh, and source JPEGs remain exactly recoverable.
- Swiss and Everest authored loose rock targets currently use simple spheres
  when this flag is off. This pilot uses a genuine scanned rock, matching
  unsimplified convex hull, exact ID/category/base score and mass. Actual
  hull vertices all fit the old radius. The terrain seat supports the complete
  hull footprint, so flat rocks don't float at a sphere's parked height.
  Moss below the Swiss treeline; bare rock at altitude. This is representative
  art, not a claim that the specific rocks were surveyed there. Other
  prop/ice recipes and magnetic mastery remain untouched.
- The existing regional terrain stream used the same oversized boulder mesh
  for noncolliding ground scatter. New source microclasts are deterministic
  terrain-cell clusters using measured slope and real terrain height, with
  54-instance cap per tile, intended exposed height below 2.5cm and no clasts
  on water, ice, powder or lava. These are tiny cosmetic gravel, not new
  invisible walls or collisionless substantial obstacles.
- Existing Upland layout, launch exclusion, physical guard, streamed collision
  budget and target occupancy are respected. Additional limited embedded
  deadwood plans are authored near existing woodland anchors using the same
  near-source collision and exact physical terrain seating. The new wood
  plans are separate from base layout/digest. The new stage placements are
  **not** accepted on appearance or ordinary-route balance yet.

## Start and rebuild

Desktop lookdev only: append `--photogrammetry-detail` to game user arguments.
`--no-photogrammetry-detail` wins. No default, Web behavior, save schema,
score or launch parameters changed; the entire pilot directory is excluded
from Web export. All originals stay available and the three native package
presets include the detailed source manifest.

Rebuild outside project with the pinned provider URLs:

```sh
python3 godot/tools/prepare_photogrammetry_detail.py --work-dir /tmp/tc-scan-rebuild
```

The script verifies source sizes and MD5, builds actual Blender LODs,
re-embeds the exact source JPEGs and compares derivative checksums. No
runtime network download or third-party installation.

## Measured focused validation

Tests on Godot 4.8/Jolt in project checkout at b30a4c + this source:

```sh
godot --headless --path godot --editor --import --quit
godot --headless --path godot --fixed-fps 120 --script tests/photogrammetry_detail_qa.gd
godot --headless --path godot --fixed-fps 120 --script tests/photogrammetry_geo_targets_qa.gd
godot --headless --path godot --fixed-fps 120 --script tests/photogrammetry_geo_targets_qa.gd -- --photogrammetry-detail
```

- Actual integrated editor import RC0 and check-only all four modified
  production source hooks + helper passed, no parser error.
- 64/64 source asset and Jolt checks; 18,390 imported near+far triangles
  across all 13 variants. Actual 30kg moving collision probe contacted the
  real 18kg source rock hull, displaced it 2.092m (non-fabricated measured
  result). This is a controlled Jolt probe, **not** a full tire run.
- Actual Swiss surveyed source site at 1557.828m altitude: original 0.7m
  radius, source hull 0.700000m max radius, 88 hull points, 21.959mm minimum
  physical seat gap before settling. Original target category/score/mass and
  park state preserved.
- Actual Everest source site at 6774.180m: original 1.5m radius, 1.500000m
  scan radius, 117 hull points, 21.958mm initial terrain gap. Same original
  mass/score. The genuine production target `_spawn()` path exercised, no
  whole world initialized.
- Actual production streamed tile `_local_scatter()` at four region cells:
  deterministic bounded real scan batches. Integrated geo tests 47/47 opt-in,
  10/10 baseline off. No complete gameplay scene, native screenshot
  comparison, GPU throughput, broad-stage reachability or Web export was
  tested in this focused pass; full release gates are still required.
