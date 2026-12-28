# Swiss resort target family: geographic career inventory and review

Source-only experiment based on released v0.4.3 / 6ec0c924. This is not a release or a photorealistic art acceptance claim.

`--swiss-resort-target-family-review` enables four materially distinct authored compound props on existing registered Swiss seats. Off by default; `--no-swiss-resort-target-family-review` takes precedence even with the positive flag and world preview enabled.

## Actual inventory audit

Recipe creation alone is not playable coverage. The audit hashes the sorted unique transformed mesh vertices and physical hull vertices at 0.1 mm resolution, separately, excluding names/colors/materials. All 102 regional recipes (17 per region) and 13 optional whimsical recipes have distinct visual shapes and compound physical geometry; no aliases detected by that geometric test. Ordinary species, generic crates/cartons and optional recipes are counted separately.

| Actual geographic career stage | Physical catalog recipe coverage | Registered / ordinary context |
|---|---:|---|
| Irish Meadows | 17 | 105 world target count; 28 ordinary animals, 55 lightweight cartons |
| Highlands | 17 | 153 world target count; 18 ordinary counted targets, 62 lightweight cartons |
| Dolomites | 17 | 93 world target count; 23 ordinary counted targets, 47 lightweight cartons |
| Caldera | 17 | 274 world target count; 18 ordinary counted targets, 98 lightweight cartons |
| Swiss Alps | 0 default; 4 optional | 8,977 registered target seats; see below |
| Everest | 17 | 1,521 sites: 263 crate, 677 ice, 581 rock identities; all 17 expedition recipes actually instantiated |

These counters are different code registries and not additive (e.g. lightweight cartons can be separately registered/streamed). Default geographic coverage of the specific 102-piece equipment catalog is 85; the experimental flag brings that to 89, not 102. The remaining 13 Swiss designs need deliberate placement/rigging and visuals/foley before they can be claimed playable in that stage.

Baseline Swiss categories are 2,011 chalet_crate, 2,255 resort_barrel, 3,053 rock and 1,658 ski_crate. Actual baseline body representatives have only a box hull (all three equipment category names) or sphere (rock); changes likewise do not claim new objects for scaled/color variants. Survey and photo-scanned rock feature flags are separate.

## Review change: real equipment with collision

A deterministic registered-seat selection assigns up to 16 each: snowshoe pair (3.2 kg), wooden toboggan (16 kg), ski rack (46 kg), loose lift seat (75 kg). All 64 selected seats were instantiated by the inventory harness with matched physical shapes/meshes and exact approximate mass. Four per quadrant per design, at least 160 m from any other selected gear, and at least 180 m from authored release points (400 m for heavy lift seats). Eligible elevations, grass/powder, local slope and support checks, water/ice, existing buildings/trees and separate optional whimsical seats are respected. These are authored game equipment, not actual surveyed prop locations.

The original complete Swiss ID/category/coordinate/original mass/radius registry remains unchanged (canonical SHA256 `01caffde1f1d70b94844bfdb2b4fb10d2ebda430bc49ce6db09c2e5f99af3f77`). Streaming rechecks support against current terrain; questionable seating falls back to original generic shape, not an overlapping/hovering compound. Actual positioning and new assembly mass are not hidden in the score ledger. Compound child collision shapes reuse the original authored matching physical components. Child mass estimates give an approximate component-weighted center of mass; Jolt computes compound inertia. Original friction/bounce/layers, base score, target identity, retirement and hit accounting stay in place. Real tire contact unfreezes the existing physical body; no new scripted impulse, teleport, velocity or bonus score. Whole-body tumble, not constituent fracture; material-specific breakage/audio are separate future work.

Source provenance: original component-built geometry in RegionalTargetCatalog + existing documented CC0 PBR maps (assets/ASSET-SOURCES.md; docs/REGIONAL-TARGET-CATALOG-QA.md). No new model download, materials or dependency. The mass/COM are design approximations, not measured ski equipment specifications. Established Godot workflow references: [ConvexPolygonShape3D](https://docs.godotengine.org/en/4.8/classes/class_convexpolygonshape3d.html), [imported collision node suffixes](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html), [Poly Haven CC0](https://polyhaven.com/en/license). No equivalent verified exact ski prop scan selected. Native/Web matched renderer shots and licensed high-fidelity models remain necessary; do not claim photoreal assets or that every combination has visually passed.

## Actual local Godot 4.8/Jolt validation

From godot/:
- `godot --headless --path . --script tests/career_target_inventory_audit.gd -- --v04-world-preview --low-quality --swiss-resort-target-family-review`
- `godot --headless --path . --script tests/swiss_resort_target_live_qa.gd -- --v04-world-preview --low-quality --swiss-resort-target-family-review`
- Repeat both with `--no-swiss-resort-target-family-review` appended (both flags present).

The actual active public player flow passed 15/15: mode hub Free Exploration -> Swiss Atlas normal stage chooser -> legal ground confirmation, then ordinary A/D + SPACE launch on heavy_truck. Pre-launch no injected score or tire velocity. Actual solver contact against SWISS-TARGET-7650: 46 kg eight-hull ski rack (original generic seat 8 kg), tire 55.34 kg, impact speed 9.957 m/s, reported normal impulse 140.976 Ns. Actual body reached 5.623 m/s and moved 1.515 m while tumbling. Ordinary base 440 points -> score 494, unique recorded hit once, correct retirement ID and unchanged career save. This demonstrates that one actually encountered compound gear reacts through the normal solver; it does not claim all four gear types have received a genuine gameplay collision.

Clean inventory result: 9/9 checks active and 9/9 explicit negative; no script errors or warnings. Both modes retain the exact 8,977-seat registry hash and ordinary category counts; four active families contain 16 actual matching bodies each, negative contains zero. The flag is not in the world-preview default list, so an unflagged release remains on the original placement/build path.

Actual public negative also passed 7/7: normal public hub and Swiss Atlas load, same 8,977 identically hashed registered seats, zero resort replacements and unchanged save. No script errors/warnings in either public run. No native/Web rendered frame or real GPU performance claim from this headless local QA.
