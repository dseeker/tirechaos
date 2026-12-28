# Existing meadow source RGB padding — optional material review

Independent source-only branch based on exact `ea2083a90e21b526b355bc3cece55d8fbfeb6f56`.
No terrain shader, terrain owner, physics, pressure, placement/RNG, grass
mesh, geometry/LOD/reserve caps, registry/default, assets or workflow
changes. Optional `--meadow-padded-grass-atlas`; explicit
`--no-meadow-padded-grass-atlas` wins. Only Grass Medium 01/02 in actual
IrishMeadowArt compact/baked and SwissLandmarks grass material. Existing
regional native Irish/Highland ecology already binds the padded atlases
in its separate shader. Existing independent OpenGrass blades/natural
leaf/pressure review separate and unaffected. No changes to shrubs,
flowers, tire material or source ground color.

## Diagnosis

Actual Poly Haven CC0 Grass Medium 01/02 existing source PNGs contain dark
RGB within and immediately adjacent to alpha-visible geometry samples.
The existing tracked `tools/pad_upland_grass_atlases.py` / 
`assets/models/upland_ground/GRASS-ATLAS.json` already derived nearest
actual valid photographed RGB (invalid iff alpha<112 or maxRGB<22),
preserving every original alpha byte and all other RGB. The regional
botanical path uses them but compact/baked IrishMeadowArt and Swiss
grass still bind raw `assets/irish_surface/*_color.png`.

The actual short/leafy grass ground scans have mean linear luma about
.199/.247 before material grading. Original Grass Medium01 actual
mesh UV weighted luma varies substantially by variant (roughly .072–.138)
and the existing Swiss first Grass Medium02 mesh ~.248. These are source
samples, not rendered pixel brightness. Swiss ground adds actual
short/leafy source scan mix, macro and muted palette; authored Irish turf
uses existing actual source cover masks and terrain scan blend. Regional
OpenGrass procedural leaf shading/natural photographed alternatives are
separate. Dark UV defects are one concrete cause of dark speckles or
disconnected little tufts; simply tinting the ground or globally
brightening grass is not a justified fix.

## Optional shader binding

Existing `plant_color` stays the exact original source alpha texture.
Both actual shaders set `ALPHA=tex.a`, original .42 threshold, original
mip/coverage behavior. Only optional RGB is sampled from the already
tracked padded source. This matters because the derivative import
preserves alpha coverage at .34 for the regional botanical shader,
whereas original compact/Swiss import preserves .42. Replacing the whole
RGBA texture would not establish exact mip silhouette. The new
conditional RGB sampler retains original alpha and original geometry,
LOD/fade/wind/tire interaction exactly; missing asset or unknown plant
falls back to existing original. Additional conditional texture sample
and existing texture residency have actual native/Web GPU cost still to
measure; no claim that shader branch is free on all hardware.

## Actual source and material gate

`godot --headless --path godot --script res://tests/meadow_source_atlas_qa.gd -- --meadow-padded-grass-atlas`
and same command with `--no-meadow-padded-grass-atlas` appended.
Both actual source checks exit0, no script warnings/errors. Verify both
captured text logs via `python godot/tools/verify_meadow_source_atlas_ab.py on.log off.log`.

Full original and derivative source SHA verify existing manifest:
Grass01 original `0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5`,
derivative `f74e78b671c51762f1672e586f848ccae35c9bcd86d3eb5f3e2f8c18094c2f17`;
Grass02 original `8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2`,
derivative `740534084c5c20ae1601c790703d18c4362972989e9d75c471817f26078aaafd`.
Actual full PNG alpha changes0, valid RGB changes0 (invalid RGB changes
788,612 and 886,244 source pixels respectively, mostly transparent atlas
padding). Source UV samples barycentric over actual imported geometry
triangles, nearest original vs padded source texels, weighting by triangle
area; not current GPU mip/lighting/framebuffer.

| Actual source mesh | Alpha≥.42 UV samples | Near-black RGB max<22 before / padded | Per-variant weighted dark before |
|---|---:|---:|---:|
| Grass01 original (9 variants) | 30,728 | 2,975 / 0 | 3.34–16.89% |
| Grass01 actual reduced | 17,038 | 1,515 / 0 | 3.34–16.89% |
| Grass02 original (2 variants) | 50,240 | 2,178 / 0 | 2.73–5.19% |
| Grass02 actual reduced | 1,974 | 51 / 0 | .20–4.53% |

The actual first Swiss grass mesh (Grass02 a) source weighted dark
2.73%→0 native mesh and .20%→0 actual reduced mesh. Every actual sampled
alpha exactly equal, no valid RGB edits. Both actual original and reduced
geometry/UV arrays unchanged. Actual material binding 24 rows per arm:
22 Irish grass variants using ordinary native / explicit low-budget
Compatibility source shader paths, first Swiss native source grass,
one unchanged herb. All 24 original alpha texture paths and geometry SHA
identical across arms; padded RGB bound only when requested, not on herb.
Sample Swiss actual geometry SHA 
`defcb0678f69bbba0a2d82dbde77aef39b626a572b9a778576cc635cee0251a7`.
Headless material binding/parser and actual source math only; no claimed
GPU shader execution, rendered alpha/mips, hardware performance or
complete game validation. Actual Swiss Web material source call shares
same helper but still requires actual browser renderer proof.

## Independent Swiss source movement diagnosis (unchanged placement)

Run `godot --headless --path godot --script res://tests/swiss_grass_ring_overlap_source_qa.gd`.
Original actual Swiss national DTM and existing pond beds, original 6m
cell source grass planner and unchanged native cap1800. Twenty 15m-ish
source moves at both lower pond banks, east valley and southwest meadow.
No complete gameplay, actual building/target exclusions or camera/eye.
Compare actual exact root positions and transform packets present in both
source-window circles:

- Intersection ≤12m of both source centers: **1,854 common, 0 lost, 0
  gained, 0 common changed**.
- Intersection ≤22m of both source centers: **11,103 common, 1,273 lost,
  1,117 gained, 0 common changed**. 22m is the existing nominal shader
  full-visible fade boundary if camera eye were at each ring center,
  not a measured actual eye/frustum. Worst source move (south lower pond
  +15m Z) 557 common, 84 lost, 60 gained in shared 22m footprint.
  Both old/new source count exactly1800.

This confirms existing center-driven candidate-attempt/cap population
changes in the broader shared source footprint even though the closest
12m actual source cohorts are already exact. It is not a diagnosis of
rendered pop on its own. Existing grass cell attempts vary with cell
center distance (34/22/9 native, 16/10/4 Web) and nearest-first cap
truncation; future separate optional deterministic candidate prefix for
full-eye-visible 22m footprint with cell-margin guard, existing cap and
actual near cohort/density proof. Do not lower existing close root
density or hide the edge to claim success. Actual survey-detail
residency/root seat transition and camera-vs-tire offset also still need
loaded real scene QA.

## Actual visual acceptance held

Capture matched Swiss close/broad lower banks and Irish compact/baked
open meadow same-state original/padded arms in actual native/Browser,
actual root packets and near cohorts equal, unchanged alpha silhouette
and contact/terrain/tire physics, no new flicker, branch shader
GPU timing/residency and full frame-ground color continuity. For actual
regional Irish independent blades use existing separate natural leaf/
pressure source candidates and their formal full runtime A/B proof. Do
not call actual alpha/UV/binding measurements a photorealistic frame or
substitute for actual renderer. No new hosted job or visual run by this
branch.
