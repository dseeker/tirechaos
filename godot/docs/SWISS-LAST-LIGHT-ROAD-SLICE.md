# Last Light-inspired Swiss forest gravel road — bounded native source scene

The earlier moving meadow scene was technically correct but visually rejected.
This new isolated location is deliberately a real photographed forest track,
not a repainted open procedural meadow or a still image placed on geometry.

* Source: same verified official 2022 SWISSIMAGE 10cm and 2023 swissALTI3D
  0.5m tiles E2784000..2785000/N1189000..1190000, ©swisstopo
  (EPSG:2056 LV95; EPSG:5728 LN02 orthometric metres).
  `road_source_layout.json` pins source identity/checksums, photographed
  digitized road polyline and measured approximate half-width (1.5–1.9m).
  Road type visually inferred as gravel, not a surveyed paving inventory.
* New exact 0.5m region [53,38], x3520..3680,z800..960; 321x321 source
  vertices on native grid, 204,800 triangular Jolt faces match query and
  rendered mesh, 12m seam feather to existing true 10m terrain. No geometry
  reshaping, road overlays, invented bumps, or route forcing.
* Near material does **not** project aerial image onto the ground. Authentic
  2m Poly Haven gravel, forest floor and grass color/normal/ARM scans blend
  according to the real road/vegetation footprint. Aerial photo contributes
  real geographic macro color only in distant terrain. 15 texture samplers,
  no procedural terrain displacement. Actual 40m surrounding source terrain
  and whole 2m national source archive used in both art arms.
* Canonical 260 proxy conifer sites come from actual aerial foliage-response
  local maxima outside photographed road edge, manually reviewed on source
  overlay. **Not surveyed individual trunks or tree heights**; scale and
  yaw plausible deterministic variation. Both A/B replace old authored
  tree/forest-fill sites only inside [53,38], preserve unchanged cylinder
  physics rules, remove sites conflicting with existing non-tree targets.
  Outside source area original random sequence and fill occupancy retained;
  non-tree target placements unchanged. No new invisible collision trees.
* Full original CC0 Poly Haven Fir Tree01 B dense hero and one optional
  young Fir Sapling C at actual source-derived collision sites; remaining
  native 3D conifer source meshes use established licensed Norway spruce
  model geometry. No rejected decimated source tree tiers or procedural
  forest billboards inside new bounded region.
* Native full complete Grass Medium01/02, Fern02, Weed Plant02 source meshes
  positioned in measured verge bands and near source tree bases. Foreground
  low forms are decorative vegetation, not independent score or collision
  obstacles. Bounded geometry and genuine original source meshes, no
  generated foliage cards. Existing rigid target identities, collider
  shapes, mass and scoring unchanged; actual Poly Haven angular rocks
  replace only those existing rock visuals.
* `--swiss-last-light-road-shared` uses identical new source terrain and
  forest collider layout with original terrain art, baseline.
  `--swiss-last-light-road-art` selects independent road PBR and new models,
  optional `--swiss-last-light-grazing` selects source-referenced physical
  sunlight profile for integrated candidate. No default/main/Web changes.
  Explicit art fails closed if actual source files or validated mask are
  absent; no claim of success based on import alone.
* Generate build inputs from exact official COGs:
  `/usr/bin/python3 godot/tools/prepare_swiss_last_light_road.py --cache /tmp/swiss-source --out /tmp/road-input`.
  Retain canonical committed `road_source_layout.json` (fixed SHA), copy
  generated `road_dtm_50cm.bin` and `road_landcover_10cm.png` into
  `godot/assets/swiss_last_light/road/`. Decoded native mask checksum avoids
  encoder variation; actual raw source checksums and georegistration fixed.
* Stage actual approved native source model artifacts, no downloads at
  runtime. Native rendering and actual Jolt route proof against fixed source
  layout are required; do not claim photoreal acceptance before looking.
