# Held Swiss foothills responsive fallen-log feasibility

**Rejected for runtime integration: source geometry and sparse registration are promising, but the unmonitored actual Jolt terrain support gate is not robust. No production source, UI setting, runtime option, public release, or hosted workflow change.** All executable changes here are under tests only, anchored to formal v0.4.4 `15a0b5ebff14b8da39f59de5697b0ecbb8f35e71`. The real SwissTargetField source remains exact blob `b565149484f4173ad9034e890a2125202944cd2c`.

## Roster and source inventory

The formal parent contains 102 authored regional catalog recipe IDs (17 per career stage), plus independent whimsical recipes. The compact career has genuine authored component mesh/hull assemblies; Swiss geographic default registered categories still use primitive boxes for ski crate, chalet crate and resort barrel and a sphere for rock. IDs alone do not prove distinct visible physical assets. The other existing licensed non-animal model files mainly include terrain stones, trees, ground ecology and the already-used crate and barrel.

Three available, distinct underused CC0 source natural objects exist in the existing desktop-only `assets/models/photogrammetry_detail` inventory: [Dead Tree Trunk](https://polyhaven.com/a/dead_tree_trunk) (Rob Tuytel, 3.051015 × .290432 × .277528m Godot dimensions, 3599 near triangles), [Tree Stump 01](https://polyhaven.com/a/tree_stump_01) (Rob Tuytel, 1.42555 × .572668 × 1.590314m, 3599 near triangles), [Dry Branches Medium 01](https://polyhaven.com/a/dry_branches_medium_01) (Rico Cilliers, three distinct .777–1.299m long variants with 899–900 near triangles). The prior optional Irish/Highland static landscape code uses these as embedded scenery, not scored movable targets. A stump is usually anchored and sparse forks have large hollow spaces requiring more careful collision; the narrow fallen log is the first finite responsive feasibility candidate. Existing representative photogrammetry, not a scan of this actual Alpine site or a newly modeled asset. No new asset downloaded.

## Geometric feasibility (not an approved runtime adapter)
The test-only field subclass uses the real parent registration, stock spawn and streaming unchanged under negative/default. For positively marked experimental targets only it constructs an equivalent finite-body initializer and test source shape. No runtime source imports this subclass.

At most 24 existing eligible chalet crate seat registrations are marked after original registration; independent deterministic ID-hash ranking, at least 180m apart, lowland grass ≤1750m with normal Y≥.85, same foliage habitat signal as SwissLandmarks and >176m from villages. No new target IDs, seeds, moving target, or scoring rewrite. Previous identity, coordinates, category, mass, points, streaming cap, occupancy and other roles remain. Experimental variant metadata `fallen_deadwood`; geometric category intentionally remains `chalet_crate` for the established wood foley and scoring. Source unavailable, changed, non-suitable live terrain or prior whimsical assignment uses exact inherited stock. Native-only test gate (per existing source exclusions); actual Web export not tested.

Original CC0 GLB SHA-256 `ddc1bc63dc4d3d1e8ce3023ed659c6f293a8d8f85472ef4f0613af2f193969c6`; source credits/CC0, original verified texture URLs and hashes in existing SOURCE-MANIFEST. Actual imported near source retains photographed PBR material and original UVs. Exact imported 2429-point geometry Qhull (180 extreme points, 356 outward triangles) computed from actual Godot face vertices deduplicated in encounter order using standard scipy.spatial.ConvexHull; orient each simplex to its outward facet equation, retain hull vertices in Qhull order and remap faces. Its original convex-solid volume .124041175m³ and centroid (.0294722,.1430652,.00725851)m. Runtime-style test verifies all source vertices against exact outward faces and actual material resources before using. 96 sampled support directions error 0. This conservative convex approximation is not a precise collision model of bark cavities or measured wood mass distribution. Original target mass retained; shape scale limited to original box all three extents with 1mm margin, min .40 and convex-hull proxy density 300–950kg/m³. Physical geometry and inertia intentionally differ in the experimental arm because the fallen log is lower and narrower than the old box. No artificial force or score.

Current terrain support computed from actual downward hull-face intersections with aligned 2m (also representing base 10m) terrain triangles, validated with current height sampler and dry footprint. Original test 4mm seat clearance; variant 24mm tested separately and rejected. Optional stable-facet diagnostic aligns a genuine underside triangular hull facet to terrain normal with vertical COM projection inside its triangle and checks actual terrain clearance at that facet. Actual native DEM-only fixture 8976 original records registry hash `8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8` unchanged; original source orientation selects 24 seats min separation192.947m, max extent ratio1.00000035 (float), convex proxy density496–936kg/m³, real source vertex/sampled-face clearance3.970–11.524mm. Stable-facet diagnostic selected16 different seats, min separation399.355m, max ratio1.00000037, clearance3.960–4.024mm. These are geometry observations, not safety qualification. Actual full geographic streamed source count differs slightly from the lightweight DEM-only fixture.

## Actual Jolt rejection

Strict test gate: no body center >1m below true terrain on any sampled physics tick, lowest actual transformed hull vertex no deeper than **−35mm**, no missing front-face Jolt terrain rays (18 samples after launch), source mass/COM/inertia finite, genuine one accepted solver-derived hit/440pt and actual material cue. The scene uses one actual production 10m physical terrain tile, production target streaming, actual TireDeformableBody with genuine solver callback, actual stage ledger and finite body; no target repositioning, velocity writes or synthetic hit after spawn. Only initial tire pose/speed configured for a compact test, not a public game menu launch or full map. Default target monitoring remains off (zero report limit). Actual source box and convex log outcomes intentionally differ.

| Real scenario | Result | Strongest accepted normal impulse | Minimum transformed hull clearance |
|---|---|---:|---:|
| Original custom COM / 4mm, immediate 9m/s, 3858 unobserved, repeated | **FAIL**, 87 ticks below terrain | 26.630 N·s | −6.605m |
| Stock original same site, unobserved | PASS, no below-ground ticks | 20.945 N·s | center remained +.437m; old test did not sample hull |
| Original custom COM / 4mm, after 36 real gravity settle ticks, same site | PASS | 26.009 N·s | −18.42mm |
| AUTO COM / 4mm immediate 9m/s, 3858, identical repeat | PASS, marginal | 26.840 N·s | −34.78mm |
| AUTO COM / 4mm, 36 actual gravity settle ticks, same site | PASS | 26.197 N·s | −20.18mm |
| AUTO COM / 4mm, horizontal 25m/s, same site | **MISS**, no accepted hit, cannot qualify | 0 | −12.21mm |
| AUTO COM / 4mm, terrain tangent 25m/s, 3858, actual incoming24.495m/s | PASS, body displaced3.110m / peak7.837m/s | 84.327 N·s | −21.93mm |
| AUTO COM / 4mm immediate 9m/s, second actual site4748, repeated in final held test adapter | **FAIL**, 72 ticks below terrain | 26.270 N·s | −5.419m |
| Same original stock box under explicit negative, site4748 | PASS, 0 below, settles | 22.568 N·s | −4.116mm |
| AUTO COM / 24mm start, 3858, immediate | **FAIL**, 85 ticks below | 26.525 N·s | −6.497m |
| AUTO COM / 24mm start, 4748, immediate | **FAIL**, 78 ticks below | 26.695 N·s | −5.954m |
| Stable actual support facet, AUTO COM / 4mm, site7583 | **FAIL strict penetration**, no complete tunnel | 23.098 N·s | −59.32mm |

On same site3858 the actual installed Jolt AUTO COM offset is 68.24µm from the source-centered custom zero; actual inverse inertia tensor relative Frobenius difference0.000173%, exact mass8kg. This plausibly fixes wrapper sensitivity in one case but does **not** make the geometry robust. The standard 12m stream unpark radius and very high-speed downhill contact can leave less settling time than36 ticks. Do not enlarge residency as a workaround; no later motion intervention was tried.

Diagnostic monitored arms are **not acceptance**: setting target contact monitoring/max16 reported contacts yielded apparently good actual support (180 contact ticks on log, 160 on original stock box at site3858), while exact unmonitored active then tunneled. The installed Godot source [JoltBody3D::set_max_contacts_reported, pinned 4.8 commit](https://github.com/godotengine/godot/blob/6b1d9928d/modules/jolt_physics/objects/jolt_body_3d.cpp) changes manifold reduction when reports are enabled. This means contact reporting can alter outcomes and must not be used merely to pass terrain QA. Direct comparisons should be uninstrumented by default; separately label monitored diagnostic results. Actual passive rays across failing unmonitored runs found the resident terrain collider in18/18 samples; the stock same-site control settled. Cause of the skinny source hull's occasional support loss is unresolved; candidate-specific failure demonstrated, not claimed broad legacy terrain failure.

## Reproduce the held result
All options below are **test-only**, no production flags/import. Final held test adapter explicitly repeats the second-site failure with exact previous raw physical JSON; no further tuning or qualification undertaken.

```sh
# Expected failure / exit1: does NOT qualify this variant.
godot --headless --path . --script res://tests/swiss_fallen_log_review_qa.gd -- --feasibility-fallen-log --fallen-log-immediate-contact --fallen-log-seat-index=1
# Expected pass / exit0: original stock under explicit negative.
godot --headless --path . --script res://tests/swiss_fallen_log_review_qa.gd -- --feasibility-fallen-log --no-feasibility-fallen-log --fallen-log-immediate-contact --fallen-log-seat-index=1
# Independent diagnostic controls (do not represent product features):
# --fallen-log-custom-com, --fallen-log-clearance24, --fallen-log-stable-facet
# --fallen-log-monitor-diagnostic (alters Jolt manifold reduction; diagnostic only)
# --fallen-log-speed=25 --fallen-log-tangent-highspeed
# No --fallen-log-immediate-contact: allow 36 actual physics ticks for settling.
```

Source geometry, registration, inertia, gravity trace and physical outcome exact raw comparison records in [QA evidence JSON](qa/swiss_fallen_log_feasibility_evidence.json). Final held positive repeated17/18 (failure deliberate); same-site final inherited stock18/18. No native/Web screenshots, actual GPU/export, public UI, full stage or visual/auditory approval. Hold source idea until a separately budgeted robust physical hull/terrain contact solution can meet unchanged strict unmonitored gate across actual sites and speed regimes.
