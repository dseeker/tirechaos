# Hollow carcass, sparse wildlife and terrain imprint QA

Godot 4.8, Jolt, fixed 120 Hz, desktop Forward+. This checkpoint
preserves the six-stage campaign and industrial tutorial.

* 296 descent assertions across 11 suites passed, plus 29 laboratory smoke
  checks (all exited 0); six campaign stages cleared at actual launch/aim
  inputs with persistent score and earned five-tire garage.
* All five existing tire geometries are closed manifold rubber shells with an
  open bead aperture and inward normal on the actual inner liner. The soft
  body prototype remains a separate experimental torus and the campaign's
  rigid collision cylinder is unchanged.
* 32 individually placed wildlife targets in Irish Meadows have imported
  animated rigs, with five species. Site placement has at least 4.8 m nominal
  separation, physical habitat/slope exclusion and no repeated object triples.
* A genuine 8 m/s launch produces contact marks, and a separately staged
  drop with 12 m/s downward velocity produces a stronger imprint (0.221 vs
  0.950 peak in the automated test); no floating marks in the air. Soft ground
  permits deeper visual marks. Marks are bounded meshes matching terrain
  collision triangles; these are visual ruts, not permanent geometry/collider
  deformation or replay-time reconstruction.
* Native close-ups of tire, grazing cow and shallow rolling marks captured in
  software Vulkan Forward+; screenshots are actual game renderings with
  manually placed inspection cameras, not concept art. Native software
  rendering is not a GPU performance benchmark. Six ObjectDB exit warnings
  remain. Chicken model, foot placement polish, more vegetation, physical
  terrain deformation and wet-weather response are outstanding.
* Original brief tracked in DESIGN-TRACEABILITY.md; full ten-tire garage is
  explicitly the next milestone, ahead of the director/Avalanche/minigames.
* Real animal rig source/version/hash and conversion recorded in
  assets/ASSET-SOURCES.md. All source models CC0-1.0.
