# Swiss full catalog: extended actual Jolt support evidence (held)

Tests/docs only atop `dd8193ade9017595a3164a9d68fe53d8591504e3` (original formal15a0 base). No production source changes. The independent 17-design opt-in candidate remains **held**. No native renderer, full public scene, hosted workflow or release run in this pass. Strict −35mm terrain support, no body contact monitoring/report limits changed, no injected contact impulse, no post-launch teleport or fabricated ledger.

## Remaining 14 designs: predeclared actual compact sweep

`tests/swiss_full_resort_catalog_sweep_qa.gd`: 94/101 actual checks, exit1. Actual registered source tile, same production sync/unpark and tire collision/ledger as prior three. One highest-normal suitable real seat per predeclared recipe, tire and 0/20 settle ticks selected before result. Eight additional designs passed all gates: lift seat, lodge chair, lodge wood box, ski boots, ski tuning bench, snow shovel rack, snowshoe pair, trail poles. Score 440 once for each. All eleven across the first and second sweeps fully qualified only for their specific compact fixtures, not a general all-route claim. Six design gates red; actual hits for sixteen of seventeen source designs:

| Design | Evidence | Result |
|---|---:|---|
| Resort map board 0543 | 265.827 Ns, 2.897m displacement, minimum −273.760mm | terrain support red |
| Lift sheave 8556 | 174.154 Ns, 1.226m, −111.791mm | terrain support red |
| Snow fence 0925 | 168.618 Ns, .605m, −332.965mm / 87 sampled ticks | terrain support red |
| Groomer track 3722 | 176.283 Ns, .203m, −36.547mm / 1 sampled tick | terrain support red |
| Snowboard stand 7704 | 7.610 Ns, positive .49m/s, .0153m movement | genuine hit, fails preregistered .02m movement bound (not a ghost) |
| Wood toboggan 2546 | true clear ray but no actual solver target contact | no hit qualification |

## Passive diagnosis and initial convex-radius feasibility

`tests/swiss_full_resort_catalog_support_diagnostic_qa.gd` actually replays the four terrain-support red bodies with passive post-solver source hull minimum position and layer-1 ray at same x/z, body state and collision shape snapshot. 28/31 exit1, same 3 substantial violations; groomer repeat passed (nonrobust; initial red retained). Actual floor ray agrees with algebraic source DTM: map board foot box −242.065mm 40 ticks after hit, agreement 0.00018mm; sheave wooden base box −148.376mm 51 ticks after hit, agreement .034mm; fence angled support rail −332.886mm *before tire hit* (agreement .079mm). Low fence velocity/abrupt rotation indicates solver support/correction, not pre-existing source mesh seat error or simple terrain sampling mismatch. Source snow fence relies on just two narrow leaning posts rather than broad feet. Map board and sheave are tall assemblies with separate low foot/base boxes. Groomer original borderline failure remains in evidence even though repeat did not reproduce.

Godot official Jolt documentation [collision margins](https://docs.godotengine.org/en/4.7/tutorials/physics/using_jolt_physics.html): convex radius is bounded by the shape's margin and project fraction of shortest AABB axis; Jolt rounds internally without enlarging the original outer shape. Too small a radius can cause atypical contact results. Original candidate set an unusually small 1mm upper bound on all shapes. `tests/swiss_full_resort_catalog_convex_radius_feasibility_qa.gd` sets **only** the four selected test source resources to stock `Shape3D.margin` 40mm upper bound (actual project Jolt fraction .08) via `--swiss-test-stock-radius`; no changed shape points/transforms/nominal mass/COM/terrain/seat/report settings. Control 32/35 exit1, stock radius 35/35 exit0; all four genuine solver hits and strict floor support. Actual exact shape-point+transform hash equal per control and active. Measured:

| Design | Original 1mm worst support | Stock bounded radius worst | True impulse / max displacement |
|---|---:|---:|---:|
| Map board | −242.065mm | −18.254mm | 265.827 Ns / 3.257m |
| Lift sheave | −148.410mm | −17.323mm | 173.520 Ns / 1.211m |
| Snow fence | −332.965mm | −15.763mm | 88.694 Ns / .948m |
| Groomer track | −5.374mm | −5.330mm | 175.595 Ns / .167m |

All stock-radius arms zero samples below −35mm. This supports a real Jolt convex-radius stability issue at the tested poses, not proof of an all-route fix or exact momentum parity (solver response legitimately changes). Further independent repeat and full original sweep, other selected sites and real public route still required before runtime proposal/enable. Snowboard stand and no-hit toboggan remain open. No broader collider, artificial torque, shape relocation, forced contact, or threshold relaxation.

Reproduce all actual compact tests with `godot --headless --path godot --fixed-fps 120 --script res://tests/<script above> -- --swiss-resort-full-catalog-review` and repeat the radius feasibility arm with `--swiss-test-stock-radius`. Run one bounded instance at a time. Raw exact structured rows, source SHA256, red controls, and parse-only outputs: `qa/v044_swiss_full_catalog_extended_feasibility.json`.

## Inactive matched visual and full public route gates

`tests/swiss_full_resort_catalog_matched_views.gd` syntax checked only. Requires native physical Forward+ and 720p actual frames; distinct arm output directories; explicit `--review-site=5719/7615/6074 --capture-dir=<dir>` and catalog positive versus negative/default. Because compact fixture uses the exact prior 10m source, separately turn native 2m survey / Terrain3D off, never alter target pose. One actual registered site, center collision tile and surrounding up to 3x3 genuine source terrain tiles, exact production shader setup and stage light setup, fixed world camera identical between arms, actual frozen registered body before/after full snapshot required equal; source input hashes and frame SHA written. This is deliberately compact regional geometry, not full stage, no moving impact clip, no image has been captured. Render quality needs actual review. Later use exact predeclared compact launch from prior physics witness for independently matched **actual** moving impacts; allow stock trajectory to differ naturally. Do not equate compared ready images with collision proof.

`tests/swiss_full_resort_catalog_public_route_draft_qa.gd` syntax checked only and separately guarded by `--execute-full-swiss-public-route`; uses actual mode hub exploration card, programmatic Atlas placement controls at prerecorded release coordinates and ordinary public `launch()`; exact known registered site, no injected hit or pose. It may legitimately fail because full 2m registry site or collision trajectory differs. Red if source ID or active placement changes, if safe placement/launch rejects, or no genuine single 440 point physical credit and actual finite movement. Learns no new route by modifying a failed run. Preserve installed/current public and all other stages. Execute only after root review in separately budgeted allocated environment. No full stage, actual 2m, Web, native screenshot or production runtime/performance acceptance claimed here.
