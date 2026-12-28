# Tire Golf: country-club scenery (opt-in review)

Independent source-only experiment based on public `6ec0c924093cedbd232500f708386eab801c0448` (v0.4.3). Existing Golf's precision 18-hole gameplay remains unchanged. This is not a real geographic golf course, not an actual playable kilometre extension, not a public release, and not a claim of photorealism.

## Why / how

The existing rectangular physical green floated above simple parallel box strips with a repetitive old tree row. Preserve actual physical edge, slopes, collider, sand triggers, launch power and heading, scoring and 18-hole route; replace that visual-only backdrop with a shared-edge terrain ring, a mowing treatment on the existing fairway and target-green material only, and real licensed tree meshes. Parkland (holes 1–6), Heathland (7–12), Upland (13–18) use distinct rough palettes and tree distributions. The visual-only ring extends 480 m beyond every side and has an exact sampled seam (no collider/trigger or overlap above the actual course). The coarse outer terrain is fictional and cannot be played. Trees use shared LOD2 batches with no extra collision, GI, or shadow casting; half-count in Compatibility. Tree roots sit on the exact rendered triangle, not an optimistic analytic height.

Use native user args `-- --golf-country-club-review`; `--no-golf-country-club-review` overrides positive, including simultaneous flags. Web source also recognizes `?golf-country-club-review=1` and `no-golf-country-club-review=1`, but the actual exported Web path is not yet validated. No flags = identical original mode. No settings UI in this source-only lane; retain default off until matched renderer, performance, UX and integration gates pass.

## Provenance and established workflow

No new asset binaries. Existing `assets/ASSET-SOURCES.md` and respective model `SOURCES.json` establish CC0 provenance. Existing `trials_outdoor.gdshader` material approach is reused in a new Golf-only shader: scanned/procedural albedo, normal and roughness, world-scale tile, restrained mowing stripes, distant macro blend. Grass005 and Ground037 are procedural PBR, not claimed photoscans. Real photographic rough is Poly Haven Leafy Grass (Charlotte Baglioni) and Grass Path 2 (Rob Tuytel). Existing source references: https://ambientcg.com/view?id=Grass005 ; https://ambientcg.com/view?id=Ground037 ; https://polyhaven.com/a/leafy_grass ; https://polyhaven.com/a/grass_path_2 . Existing pinned Tevy v1 CC0 silver birch and Scots pine from `assets/models/upland_mature/{silver-birch,scots-pine}/SOURCES.json`; exact converted GLB SHA256 respectively `e5d92b119b8a5a09796ff6a41283dcfb109181cecd93871cca9e599a1bc4a1a5` and `9c53b0493b529f873f232e40e70e9a1668acb50be82ab1b8ff689fb0c24c40ab`. No paid or unlicensed assets, no new geometry survey claim.

## Actual local validation, three arms

Godot 4.8 headless original `tests/advanced_trials.gd -- --golf-only-qa` passed 92/92 in default, active and conflicting negative. All three drove normal actual 18-hole Golf, 22 launches, 18 green successes, 24 strokes, 54 par, 2550 points, 641.623m and 105.767 actual cumulative rolling seconds. The 22 result lines and normal persisted record bytes are exact across all three, not approximate numeric agreement. The dedicated recordless `tests/golf_country_club_review.gd` passed 33/33 default, 69/69 active, 33/33 conflicting negative: actual keyboard Space and Right input, 360° heading, goal and physical collider/ray parity, natural first-hole success (125 points, tick341), actual hole2 penalty (tick132, score unchanged), natural hole8 green (tick474, 275 points), actual hole18 penalty (tick529, score 275). Four shots produce 22 sampled actual physics rows, exact across all three. New rings in holes 2,8,18 had 6,192/6,408/7,344 triangles and exact 100/106/132 seam vertices, with independent mesh-root measurement under 0.3 micrometre. Source test and strict log/record comparator are included.

- Dedicated witness SHA256 `fc42cfe2e8b284f07579932008c99fa7d3edb6cbf510b5dfe3c0f782b01d89bb`.
- Full normal 22 result lines SHA256 `e3033246363f3fa8aa60fc0a73f647899b0dce4a0608e9ddde0ccf1a699b811c`.
- Normal record bytes SHA256 `e9ce14f13933232dba865b01ea60fabc54b6eb7be05251b8644fedc35b4bf970`.

## Actual local rendering and honest visual review

`tests/golf_country_club_capture.gd` records actual Golf scenes, with a real Space shot and real green success before recordless chapter fixtures; no mockups. Native GL Compatibility Mesa llvmpipe 4.5, 960x540, fixed 30fps; temporary local Compatibility project settings disable physical light units and TAA (original project restored, not committed). Matched camera coordinates/rotation/FOV, goal, tire physics, tick, strokes and score. Off and forced negative PNG bytes exact in all four camera states:

| Actual frame | Default SHA256 | Active SHA256 |
|---|---|---|
| Hole 1 aim | d5626df59e3fc4a68c7f125d374fbc2f161b1b66fb9a8f4e504101774c6ab6e3 | 14895c786b08f6d08b0a8a8e80fe1e7c3d9a831f5ba89ca182f0662c231be315 |
| Hole 1 rolling tick120 | 81dde2e308cafa80c11c99eff18f0179c9cda71e91ad5ad6b018412b3e0c9f7a | c81b71f46f94882143d767ea4fe12f2519474f59e4b9b9ed14a2631b278964c6 |
| Hole 8 aim | f164b3cebda31dd3a211c640661cfdc4a78f232f5e1d3d01bd511a1fd87f1002 | b5f83a76cc0e6329eb7fdf0725fd45f92b479e7e8f13955c2e64dc8b768abbbe |
| Hole 18 aim | d283371b7434f3780bad64d0b988edda6d5eff0c41dbf8a0382d81fa372b4a4f | f9a5d5a9c15d49918c52799b1f78ed8b31f5e538f82bf00292d4bd080aeef9d2 |

The large abrupt floating edge is gone. Mown course edges remain readable, the flag and green still indicate the target, and existing cream sand hazard discs are conspicuous; actual hazard score and trigger are independently verified. Three rough palettes give some distinct chapter context. Physically correct source tree meshes are visibly fuller than the prior row. This is visibly not a photoreal country club yet: horizon is shallow/empty, trees sparse, blue cube obstacles and pale flat sand discs are visibly stylized, and fairway perimeter remains straight because actual physical course remains straight. Do not equate this local software result with actual Web, Forward+, native physical GPU or final art. Next matched gate should check those real renderers, hazard and goal visibility in different graphics settings, public hub navigation, frame time and memory, then decide default via feature flag. Separate future gameplay design for expanded/longer holes and physically authored rough/hazards; do not extend this cosmetic experiment into gameplay by stealth.
