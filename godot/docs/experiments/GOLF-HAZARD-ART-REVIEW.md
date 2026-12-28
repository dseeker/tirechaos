# Tire Golf: sand, course obstacles, and mown edge (optional follow-on)

Independent source-only follow-on to `eb9666f1ef616b445f9e7591a0fc13a5c5f65552`, country-club source candidate. Do not treat either experiment as public, approved default, finished visual art, new physical course, or real surveyed golf geography. Both flags default off and may be used independently.

## Scope and reversibility

Native user args `-- --golf-course-hazards-review`; `--no-golf-course-hazards-review` wins over simultaneous positive. Web source reads matching query names with `=1`; actual exported Web not yet tested. Independent optional country-club flag `--golf-country-club-review` enables the backdrop; hazards can operate with or without that flag. Rough/fairway transition is applicable only when the country-club backdrop is active. The original country-club turf shader is preserved byte-for-byte; only the additional opt-in swaps to a separate edge-aware shader.

- Sand: original authored irregular alpha edge nominally within exact 1.25 m trigger radius, procedural grain and rake wash, existing licensed PBR micro-normal and roughness, visually darker shallow lip. Overlay sits only 0.009–0.039 m above the exact existing triangle surface. No actual cut/depression or deformation (would change physics); no altered physical floor, sand penalty predicate, target, scoring, or trigger.
- Static obstacles: preserve original visual box mesh and exact matching StaticBody/BoxShape dimensions and transform. Blue cubes become stone-wall blocks and yellow ramps become timber practice jumps. No altered collision hull, mass, bounce, angle, actual ramp path, paint or game controls. No fake scanned object claim; these are licensed materials on original simple geometry.
- Edge: shader-only irregular fade from striped fairway into exactly the same chapter rough scan, normal, tint and macro blend, matching at the existing boundary. No added rough collider or physical area. The physical rectangular bounds remain unchanged and no rough playability is implied. Future real course width/shape and terrain hazards require a separate gameplay design.

## Asset provenance

All assets already in the repository and credited in `assets/ASSET-SOURCES.md`. No downloads, new asset binaries, paid assets, or new rights assumptions. Original procedural sand shader with existing ambientCG CC0 [Ground037](https://ambientcg.com/view?id=Ground037) normal/roughness (procedural PBR, not a GOLF sand photo scan). Poly Haven CC0 [Stone Wall](https://polyhaven.com/a/stone_wall), pre-existing original 1K JPG diffuse/GL-normal/roughness in `assets/terrain/alpine_architecture`, exact source manifest there. Poly Haven CC0 [Raw Plank Wall](https://polyhaven.com/a/raw_plank_wall), Dimitrios Savva, pre-existing 1K diffuse/GL-normal/roughness in `assets/industrial`, exact original API source/hash manifest there. Fairway and rough use same previously pinned Grass005, Leafy Grass, Grass Path2 and Ground037; no new material or physical source claim. Source tests independently inspect actual resource type, texture assignment and exact original mesh/shape sizes.

## Actual rendered comparison and critique

Four matched real Golf scene frames on native Mesa llvmpipe GL Compatibility, 960x540 fixed 30fps. Actual first-hole public Space shot, then explicitly recordless valid chapter visual fixtures. Temporary local project disables physical light units and TAA for Compatibility; original project restored, not committed. All actual camera coordinates, rotation, FOV, tire positions, ticks, goals/radii, strokes and scores identical across arms. Default and simultaneously negative PNG bytes exact, and each also matches prior committed country-club active sample bytes. Final active frames:

| Capture | Off/negative SHA256 | Active SHA256 |
|---|---|---|
| Hole 1 aim | 14895c786b08f6d08b0a8a8e80fe1e7c3d9a831f5ba89ca182f0662c231be315 | b1d7ab510a8e15ad0da23b8b58d3c946c88554dfb12e26fe1a98fd27384e0cc3 |
| Hole 1 rolling 120 | c81b71f46f94882143d767ea4fe12f2519474f59e4b9b9ed14a2631b278964c6 | 5ec42a9fe8f7f56cbee1aec3ef9bdff37dc9ecf74359113fd29571fd58b3c767 |
| Hole 8 aim | b5f83a76cc0e6329eb7fdf0725fd45f92b479e7e8f13955c2e64dc8b768abbbe | f7a84b487c693b21c27aae19d7ac10ce1ccaadea234c8cef2a392da7edf51f9e |
| Hole 18 aim | f9a5d5a9c15d49918c52799b1f78ed8b31f5e538f82bf00292d4bd080aeef9d2 | d985b42ae836e1ba6ebba9f0e15a02246576232b14613886bd2fed0af1fdb242 |

Previously inspected first art attempt: sandstone/cliff block appeared wood-like, dark sand looked muddy and difficult to distinguish from Heathland rough. Final stone wall source and neutral pale sand improve material legibility, visible wood jumps replace yellow rectangles, feathered course perimeter is less artificial than a hard rectilinear stripe. Exact original obstacle silhouettes preserve physics affordance. Sand is deliberately near original visibility in distant aiming views; fine grain and subtle optical depth remain difficult to distinguish at long range, and actual physical ground is unmodified. Stone and timber are still box silhouettes, distant sparse trees and rolled flat horizon remain stylized. This is not a photoreal venue. More physical variety and genuine course geography/out-of-bounds signaling need a separate approved gameplay redesign. Native Forward+ and actual exported Web hardware validation still missing; retain default off.

## Exact final source gameplay gate

All final processes sequenced one Godot process at a time after the local visual render, Godot 4.8 headless fixed 120fps; original all-18-hole normal-record test 92/92 in default, active and conflicting negative, actual 22 launches, 18 greens, 24 strokes, 54 par, 2550 points, 641.6m physical distance. Final dedicated detailed recordless tests 81/81 in all three, and hazard art independently without country-club 45/45. Actual natural green and sand-trap outcomes retained. Active chapter checks found 2/2/3/4 bunkers and 2/2/6/8 original solid obstacle meshes in holes 1,2,8,18, with 0/0/3/4 actual ramps, zero trigger-probe failures, zero visual/collider size difference, maximum radial numerical error 1.073 micrometres, actual maximum overlay relief 0.037012m. Goal, hazard predicate, original mesh/collider rays and original physical four-shot witness exact. `tests/verify_golf_hazard_art_review.py` returned GREEN with exact three-way physics/course/record bytes and actual renderer metadata/default-negative framebuffer checks. All three SHA256 hashes equal prior country-club experiment, not merely close:

- Dedicated witness `fc42cfe2e8b284f07579932008c99fa7d3edb6cbf510b5dfe3c0f782b01d89bb`.
- Full normal 22 result lines `e3033246363f3fa8aa60fc0a73f647899b0dce4a0608e9ddde0ccf1a699b811c`.
- Normal record bytes `e9ce14f13933232dba865b01ea60fabc54b6eb7be05251b8644fedc35b4bf970`.

No release/default change, hosted workflow dispatch or physical GPU claim. Real native Forward+/Web gate and larger Golf course UX separate future work.
