# Industrial photo-reference art pilot

Experimental opt-in `--industrial-reference-art` on the existing full 340 m × 76 m Tire Lab tutorial. The ordinary launch, 89 target placements, score values, body types, friction, masses, terrain triangles, five district gates, boundary and compact lesson remain unchanged. The stable/default world does not activate this pass.

This source responds to the reference-photo audit (`PHOTO-REALISM-BENCHMARK.md`). The photo imagery is not a game texture or packaged asset. The art kit uses already attributed CC0 sources: Poly Haven damaged concrete floor, rusty metal 03, rusty iron, galvanized sheet metal, rusty metal sheet, raw plank wall, and existing crate/barrel models; source URLs and byte verification are in `assets/industrial/SOURCES.json` and `assets/ASSET-SOURCES.md`.

- Five existing gantry structures receive box-girder casing, joint/flange plates, cable conduits, trolley guide rails and bolted hardware. Original closed structural collision envelopes remain visible (no fake walkthrough openings).
- Eleven containers receive actual trapezoidal sheet-metal corrugation at ~34 cm pitch, 4.7 cm relief; four playable warehouses receive corrugated upper cladding/pier infills and roller shutters; six exterior service sheds receive inward-facing cladding and standing roof seams. All additional trim is render-only, within or close to the existing envelope; exterior sheds remain beyond the physical failing edge.
- Actual dynamic pallets receive 5 deck boards, 3 runners, 9 wooden blocks, 15 nails, and local-triplanar scanned wood. Toolboxes, reels and canisters receive structured metal/wood/cable details inside their pre-existing physical envelope. No new target colliders, changed scores or moved targets.
- Optional ground shader adds staggered concrete slab joints, restrained slab ageing, spalled aggregate, irregular working-pad oil stains, tyre scuff variation and roughness/normal modulation, with mip/derivative-aware seam widths. It changes material shading only, not terrain elevation or physical response.
- Static small structural pieces are grouped by material/shadow tier and district in bounded MultiMeshes. Container/warehouse/exterior trim and moving pallet boards/nails merge their actual original mesh vertices in parent-local coordinates by material, preserving triangles and local PBR while removing redundant draw nodes. Corrugated panels have actual measured geometric depth. Native and Compatibility render budgets are independently reviewable; no visual acceptance is claimed by a headless parser or material fixture.

## Verification

Run the ordinary scene measurement fixture on exact baseline and candidate:

```sh
godot --headless --path godot --script res://tests/industrial_reference_kit_unit.gd
godot --headless --path godot --script res://tests/industrial_reference_art_qa.gd
godot --headless --path godot --script res://tests/industrial_reference_art_qa.gd -- --industrial-reference-art
godot --headless --path godot --script res://tests/industrial_course_qa.gd -- --industrial-reference-art
```

Matched native view fixture (not a playtest; real camera inspection across all five districts and pallet geometry): `res://tests/industrial_reference_art_views.gd`. Run the same renderer, dimensions and camera settings with `--capture-dir=...` and only add `--industrial-reference-art` for the candidate. Keep actual natural route QA and discrete GPU performance separate; inspect all views for material seams, physical appearance/geometry, photo-style exposure and excessive draw calls before enabling this profile by default.

## Material correction after first actual matched native views

The first real 960×540 software Compatibility six-view comparison showed better true corrugation, staggered slab joins, structural seams and physical pallet construction, but the yellow-painted steel scan was inappropriate on warehouse cladding and aged wood rendered overly dark. Those tones were rejected. Neutral grey galvanized/raw steel with authentic rusty blue-grey weathered sheet (correct 0.87/2 m scale) and light warm raw pine (1.87 m scale, local mapping) were selected from official CC0 scans. Actual assets are imported mipmapped with GL normal and linear data channels. Re-capture the exact same views before promoting the correction.

### Observed actual checks and captures (25 December 2026)

- Geometry source `fe248d3`: ordinary expanded tutorial baseline **6/6**, reference candidate **12/12** checks. Both authored physical signatures exactly identical: 112 static bodies (`a3701de6b92c3cda9517dfab2d143f8acac8dd110dbb93efa3db1abf58f59845`), 89 physical targets (`b975088b75a471c2725c5b2290c549ebe4738cb6bb2cc4be1cecdda11a192e7d`), authored placements (`de972191a79e4ca3df4bfb155c3c6e11fb7eea5aa960c9de3b7601f7fa01f6d3`). Twenty-five actual terrain rays matched retained triangle heights within 0.000054 m; visual/collision faces are identical. All five sections covered. Actual resource counts: 21,620 corrugated triangles, 337 boxes in 35 batches, 1,009 original box pieces consolidated into 67 material-local meshes, 135 nails retained, 35 detailed movable props. No new child colliders or score on setup.
- Natural actual tutorial candidate **17/17**, real legal release 405.392 m path / 56.842 seconds / four hits / 410 points, all five districts, physical rest 1.158 seconds. Alternate +6°/10 m/s actual release 340.062 m / 36.208 seconds / three hits / 280 points, all five districts and genuine out-of-course result. Compact lesson and return navigation retained. Existing industrial trace validator exit 0.
- Corrected material source `8054a1d`: imported palette and geometry resource fixture passes all nine actual source bindings, original 1K mipmaps, physical scale, and retained construction geometry. Six actual software OpenGL Compatibility 960×540 before/after cameras across all five districts and pallet close matched exactly; original source project hash restored. No shader/script errors; no external image manipulation except board resizing. The neutral/rust patina metal and raw-pine correction visibly addresses the rejected yellow warehouse and dark pallet material. Compared with original baseline, percentage of pixels with >3 channel difference is 24.5%, 48.3%, 16.6%, 6.5%, 44.0%, 31.4% respectively across the six views. Pixel change is not a quality metric, but confirms the actual scene has changed.
- This is an incremental visual improvement, not a fully realistic factory: plain outer earthworks and basic building massing remain, and the original high-frequency concrete is still susceptible to visible grazing-angle aliasing. Keep opt-in pending whole-world visual acceptance and actual hardware GPU performance; the software Compatibility frames are not Forward+ GPU approval.
