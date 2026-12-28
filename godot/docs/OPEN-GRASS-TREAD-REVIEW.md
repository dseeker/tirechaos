# Optional independent source blades and actual tire contact tread
Explicit `--open-grass-tread` on regional Ireland/Highland world profile activates individual source-derived blades atop the proven V3 stable cell streamer. Default remains unchanged, and explicit legacy stream wins. Source pin MIT OpenGrass v0.3.1 b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094; original inert code and attribution at addons/open_grass_tirechaos/.
Every blade root comes from a deterministic world metric cell/layer RNG, actual regional terrain physical collision height and existing shared habitat masks (2m mask sampling, exact accepted root height), lake and clearance exclusions. No GPU root relocation or grouped turf pots. Distinct fixed core/detail/close source blade profiles stay resident under V3 world-distance guards, prewarming and faded-only reclaim. Existing ferns/heather retain their exact prior V3 root generation/IDs. The optional budgets count individual blades, maintaining old global triangle ceilings. No new collider or force; individual grass cast shadows disabled to avoid blade shimmer while actual terrain/structure shadows still received.
The visual tread estimates width/contact length from actual tire spec, solver ground manifold positive impulses, weighted true contact point, load, velocity tangent and slip. Connected positive frames stamp a bounded directional footprint, not tire center/radius. Non-ground contact, airborne, and non-active run invalidate the segment. Sparse 8m pages at 3.125cm resolution retain directional compression/absolute timestamps and recovery, with protected visible pages; texture updates bounded (native 12Hz, Web 8Hz). Exact original collision and score/trail event counters preserved; optional grass-only legacy body-centre overlay hidden to avoid duplicates. This is visual compression, not simulated turf mass or displaced terrain.

Appearance review refinement: use fine narrow-base/curved mid-leaf/tapered silhouettes, source-derived individual blade arch and varied tilt, renderer-consistent default diffuse/backlight and upward normal blending; denser short pasture close field with cheaper 3-triangle Web profiles against the same global triangle ceilings. Verified V4 low close camera+tire-seat guard 22.5m from upstream game review commit c969ad832c2e6a0ef2cbd35ed377070622a82daa is applied only to the OpenGrass opt-in; legacy V3 is unchanged. Sparse page metadata updates atomically with the uploaded texture and four-cell interpolation crosses real neighboring pages; positive actual manifold and pressure proxy semantics unchanged.

Plush field refinement: higher independent short curved blade density and width, five native blade triangles in the close stratum (original total renderer triangle caps unchanged; independent instance caps 165k Web / 210k native, native close changed 7→5 triangles to limit draw cost); existing verified ambientCG Grass005 (procedural with bitmap elements, not photoscan) original albedo and GL normal detail 1.35m limited to actual green landcover weights and fades smoothly in distance, not dry/road/rock, layered with the unchanged Poly Haven Leafy Grass photoscan and existing habitat masks. Compatibility adds optional source normal only where opt-in meadow turf applies. Regional 8m page key index texture uses O(1) exact slot reads and validates uploaded slot metadata, updated atomically with the original actual contact atlas; native readback also verifies actual uploaded index.

Ground source provenance: [ambientCG Grass005](https://ambientcg.com/view?id=Grass005) CC0 original package SHA-256 58a7fb7f32c44a86879483325b62781d04e0ab8f70b0f70ede36c8f1726f8a22, current existing bytes short_grass_albedo.jpg 5fd8edc1a04e2b9b093229dd0ec41f29668dda9fc698f6610b12cdd83b7690cb, short_grass_normal.jpg f89e3a1701511d379a9772774ec6b9d7b7ccf3e944fdcc2b98c09dee4cfd804f. Existing Leafy Grass is actual Poly Haven 2m photoscan, unchanged source. No geographic/site-specific new ground claim.

## Optional actual contact material bridge

`--open-grass-ground-contact` additionally requires `--open-grass-tread`; `--no-open-grass-ground-contact` wins, and legacy/default remain unchanged. Supported live regional or Irish mapped landcover shader paths (Forward+ and Compatibility) bind the exact same actual solver atlas, page index, uploaded epoch metadata and recovery clock as the independent grass blades. Distant scenic aprons and unsupported alternate terrain materials are not affected. The shader samples the unwarped metric position, blends the existing source Sparse Grass albedo according to real contact pressure/recovery and locally flattens the PBR normal; no body-center strip, new collider, physical terrain deformation, or enlarged contact footprint. A separate local short turf calibration and subdued blade palette reduce the contrast of bright isolated stalks in Irish Meadows, while retaining drier Highland character. This is a visual review candidate, not a claim of photorealistic or proven gaming-GPU performance.

The existing two actual ordinary legal child/ultra tire source routes remain physical witnesses. The optional native QA adds a paired actual earlier-contact fixed-camera ground-material ON/OFF capture at unchanged tire transform and simulation clock; the candidate status reports whether an actual supported shader is bound. Prior authored preview routes are not surveyed geographic maps, and the optional source should be visually checked on actual named surveyed terrain before a broad shipping default.

## Optional actual photographed leaf albedo

`--open-grass-leaf-albedo` requires actual `--open-grass-tread`; explicit `--no-open-grass-leaf-albedo` wins. A tiny separate `32×256` RGB texture is remapped from one exact connected original Poly Haven Grass Medium 02 CC0 leaf RGBA island, using only nearest valid opaque source pixels. The retained source PNG SHA and original provider diffuse/alpha hashes, source component bounds, sample coordinates/pixel witnesses, output RGB and file hashes are in [`assets/irish_surface/open_grass_leaf_albedo.source.json`](../assets/irish_surface/open_grass_leaf_albedo.source.json); reproduce using `tools/derive_open_grass_leaf_albedo.py`. No new procedural noise, painted detail or texture-derived physical geometry. Existing mesh UV.y is root-to-tip and UV.x transverse, with existing deterministic hue choosing a mirrored side. The source albedo modulates relative reflectance against the existing local blade palette, fades 8–18m, and retains exact root/mesh/contact behavior. This is a separate source-only experimental detail, not visual acceptance or proven hardware performance.

## Optional measured photographed leaf form (source review, held)

`--open-grass-natural-form` additionally requires the actually active
`--open-grass-leaf-albedo` source. The explicit
`--no-open-grass-natural-form` or source-albedo negative wins; defaults and
previous optional behavior are unchanged. This branch carries the separate
active-contact clock correction and does not change the actual terrain,
tire, solver contact, tread pressure/width/footprint, root candidate placement,
or registry/default. No hosted dispatch or claimed native/Web visual acceptance.

Real source measured silhouette: the exact connected Poly Haven Grass Medium
02 CC0 RGBA alpha component (10,150 actual texels) has projected length
504px, max median width 28px (5.56% width-to-length), and a broad root/mid
section unlike the previous thin spear. Sixteen exact sampled cross widths and
center offsets, source hash, license and method are in
`assets/irish_surface/open_grass_leaf_form.source.json` (reproduce
`tools/derive_open_grass_leaf_form.py` and generated shader include). The curled
photo tip overlaps the projected x-axis; the actual last mesh tip is
explicitly tapered, not a purported measured 3D leaf. Actual photographed
texture remains unchanged.

Authored 3D posture uses deterministic per-root height/width variation,
lower arch for most leaves (a minority more upright), source-measured lateral
centerline, leaf twist, varied knot placement, and modest individual
directional flex around the actual positive solver contact direction. Wider
basal/mid leaf profile and lower arch aim for visibly plush sward rather than
isolated vertical needles. This remains a hypothesis until actual native/
browser framebuffers and hardware performance are examined.

The first candidate increased native close geometry to 7 triangles; in live
local headless heavy Highland test it physically matched all 36 exact rows,
entire atlas/index bytes, and all four actual CPU root cohorts, but had
10 denied near cells by sample170 and +1,337 newly committed near roots
versus baseline0 during run/recovery. Rejected despite individual QA passing.
Final source instead keeps original 3/5/5 native and 3/3/3 low triangle profiles,
the original role count, root seed/density and all original global and
per-stratum triangle/instance limits. Native close profile is now t=[0,.19,.63]
with deterministic per-root interior knot parametric variation. No additional
draw calls. Actual 5-triangle tuned local import successful, actual legal heavy
run passed positive contact, exact CPU support and zero near denied cells
at samples35/95/170, actual 65-frame pause with no atlas/tire/game change,
and existing global cap; shared local memory killed Godot (exit137) during long
recovery before full final trace. Tuned full physical/atlas gate is **not
claimed complete**. Local `tests/open_grass_natural_form_qa.gd` supports exact
active solver tick, photographed source identity, actual named Irish mapped
child default or authored Highland legal mining release, source geometry,
committed near CPU sample hashes, strict near denial and final near add/remove,
and full recovery. Explicit `--grass-natural-short-local` limits the local
fixture to the real contact/physical window; not a full recovery or actual
native/Web rendered gate. All source tests remain separate from the official
heavy contact clock retake.

Later sequential local capacity recovered: the tuned 5-triangle **scoped**
actual authored Highland mining contact-window passed negative26/26 and
positive30/30 including actual65 global-frame pause; all36 physical sample
rows exact, all four committed CPU root cohorts within8m physical tire
identical (25,080→25,451 roots; max support 3.9µm), no near denied/add/remove,
whole live 3-second RGBA atlas
`732bda40f6c944f9d433c97dfa169fc1a2f7863af9cf553ddd4061fdcb69aaca`
and page index
`6a0f84eb8f4611d2e6327d5a4ca7922b4a6c8cda6d7b5f9da4b749398939942a`
equal across arms (336 accepted contacts/323 stamps). Maximum sampled
165,672 roots and1,323,718 triangles, below unchanged 210,000/1,450,000 caps.
No actual new rendered visual proof or full recovery result claimed.

Separate actual named Irish mapped default ordinary child route (GLO30 DSM
30m, 2m mapped 2018 land cover, not LiDAR) remains **RED** in both source
dependency-negative and enabled natural arms: 29/33 and 33/37 assertions
(the same four strict near residency failures), 29/30/29 denied near cells
at samples35/95/170, +53,676/+53,626 near CPU roots during the window.
The original opt-in named dense grass baseline is the limitation, not
something to hide by weakening the new shape review. Both real physical
24 rows and all four actual 8m CPU root cohorts match exactly; identical
161 actual class1 contacts/161 stamps, whole live RGBA
`23c8348d169cef1c2b9753bed5eb7dd32d2dc5917aa6ba52812104e6abb48267`
and index `18e7cd0966c581657bb6b4a26e7625885d70a39b16b2a0154cff5dd561a37433`.
Ordinary child hit/score 320 preserved. Need separately scoped authentic
mapped-source density/prewarm tuning before named Irish visual qualification;
no such tuning mixed into this morphology branch.
