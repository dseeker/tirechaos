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

### Bare-rock palette follow-up

High-altitude Swiss and Everest no longer repeat one slab: Rock 09 plus the
existing licensed [Boulder 01](https://polyhaven.com/a/boulder_01) irregular
boulder and [Rock 07](https://polyhaven.com/a/rock_07) angular weathered stone
are selected deterministically by target ID. Boulder uses its existing
2,200/330-triangle upland near/far derivative; Rock 07 uses its existing
4,000/120-triangle volcanic near/far derivative. The new helper rebinds the
actual existing source PBR resource to the derivative (validated identical
albedo/normal/roughness texture resource identity), never duplicates or
downloads these source model files. Actual far bounds are re-fit to the near
source as needed. The lowland seven-piece moss palette and prior opt-out
behavior are unchanged.

The same hull fit confines each selected shape inside the original sphere;
all use the exact previous target ID, mass, category, points, and physical
stream state. The actual regional bare clast batch includes all three source
silhouettes under a second explicit 18,000-triangle cap in addition to the
54-instance cap, using cached per-variant triangle counts.

Focused follow-up results on the actual independent project:

- 82/82 source and physical assertions. The controlled 30kg moving probe
  genuinely contacted each 18kg source rock; target displacement 2.092m
  (Rock 09), 3.625m (Boulder 01), 4.277m (Rock 07).
- A real emitted deterministic bare clast cell: 54 instances, 10,480 source
  triangles across all three bare variants, below both caps.
- 69/69 opt-in production geographic/terrain-stream checks; 10/10 baseline off.
  Actual Swiss high-altitude source site 2,102.169m uses the Boulder 01
  hull with 0.900000m maximum radius and 22.120mm minimum initial seat gap.
  All three actual Everest target-field bodies at 6,774.180m have their
  original 1.500000m radius and 22mm initial actual terrain seat gap; distinct
  hull point counts 117 / 119 / 303. Rendered bound and actual collision
  hull bound match within 4mm QA tolerance.
- Source-only parser succeeds for updated helper and both test suites. Still
  no full native world visual review or run-balance acceptance claim.
