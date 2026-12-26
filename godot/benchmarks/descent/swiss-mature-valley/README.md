# Swiss mature valley scene revision
Baseline: 6a443304806e7d7082448c1ec02d76ba559ead1d.
Final visual source: bb441bc67a3b5f981e5230b34d745b06227c8254.
The visual revision does not modify any survey height or collision terrain,
village building footprint, original tree site ID, original scoring target,
score rule, pond boundary, or launch position.

## Actual redistribution-safe source art
- [Tevy Norway spruce v1](https://tevy.dev/models/norway-spruce), CC0 1.0.
  Original LOD1 and LOD2 meshes are 14,282 and 2,520 triangles, with 12,152
  and 2,370 complete authored source foliage-card triangles respectively.
  The original meshopt/KTX2 data is reproducibly transcoded for Godot 4.8.
  Exact URL, SHA256, conversion and texture alpha evidence in
  assets/models/mature_spruce/SOURCES.json and IMPOSTOR.json.
- Runtime transforms include actual glTF node scale/translation and measured
  wood root, so the real source geometry is seated at Y=0. LOD1 source bounds
  10.301 x 20.599 x 9.899 metres, LOD2 10.003 x 20.272 x 9.966 metres.
  Source alpha cards remain scissored/cutout, never the older opaque geometry
  island hack. Actual masked source textured 4-azimuth impostor atlas baked
  with deterministic triangle raster + z buffer for distant two-triangle quads.
- Existing CC0 Poly Haven leafy-grass and grass-path photographs, normal and
  roughness channels retained. Real meadow color is low-frequency actual
  source sampling and near two-scale photo blending, rather than inventing
  extra terrain height. Sampled alpine path ribbons are purely visual and
  only exist near a village. Existing structures and collisions unchanged.
- True Swiss 10m national survey already underlying the entire playfield:
  desktop far fan spacing improved from 80m to40m (actual sampled fan centers
  20m apart from cell boundaries), exact10m peripheral posts preserved.
  Actual Web keeps80m far visual budget. Neither path changes actual contact
  geometry. Native optional Terrain3D uses same calibrated meadow palette.

## Spatial and physical evidence
- All original16,371 sites retained, 10,291 additional genuine physical
  woodland sites across117 tiles in 10.24x10.24km geometry, only grass habitat
  below treeline; no new scoring IDs. Generated patch stands clear existing
  target coordinates by >=8m; physical trunks active near subject and
  independently proven by real Jolt lateral ray.
- Verified 5/5 woodland QA, 16/16 final art QA, 20/20 open terrain QA including
  121/121 actual contact ray heights, exact full tile perimeters, six settlements,
  four ponds, and bounded physics residency.
- In actual 960x540 native GL Compatibility software capture, actual
  near cap32/mid64, 46 active real trunks at chosen lower-valley subject,
  1,800/1,800 native grass transforms and tree transform exact readback.
  Draw budget and sampling verified; no claim of GPU performance or final
  photoreal quality. Actual wide still has schematic architecture, nearby
  mature source trees visibly improve canopy but future asset/environment
  pass remains needed.
- Three stage poses native rendered from exact audited camera locations with
  physical units disabled for software Compatibility audit; restored project
  setting after capture. Final smaller damp-earth path visual edge captured
  in matched village camera. Actual headless physics tests do not pretend
  the dummy renderer returned native draw transforms.

## Real unassisted routes and limitation
Original complete optional radial campaign suite in normal headless realtime
passed11/11. Seat3 at225° travelled966.003m, dropped429.565m, with1 physical
hit/765 score; seat4 at135° travelled2,626.511m, dropped561.899m, with7 physical
hits/3,191 score. Both natural RUN COMPLETE, distinct endpoints, all camera
samples framed, actual score events conserved. No teleports/score injection.
An independent isolated seat4-only fixed-FPS diagnostic returned after a much
shorter272.29m natural rest, 2 real hits/1,011 score and 44.676m drop, and did
not meet the original optional route length benchmark. The game correctly
ends a natural rest; this diagnostic flags order/frame-step sensitivity rather
than claiming all releases follow fixed paths. Full standard CI fixed-FPS
suite must be checked separately. Both logs retained.
The complete original two-route suite also independently passed11/11 using
the campaign runner's fixed-120 FPS physics and low-quality command flags.
Both route rows exactly reproduced all realtime results including positions,
path, hits, score, drop, frame count, and targets. This establishes
repeatability of the complete benchmark while retaining the isolated
first-release sensitivity observation above.
