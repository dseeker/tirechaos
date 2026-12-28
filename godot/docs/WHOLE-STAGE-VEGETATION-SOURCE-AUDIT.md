# Whole-stage vegetation source audit and optional Schlern scrub root correction

Isolated source review based on `ea2083a90e21b526b355bc3cece55d8fbfeb6f56`.
The original Schlern habitat script blob `fef05fffbd8cf3a49ba5f5b5df0eb522a7c4b738`
is also the exact unchanged file at formal v0.4.4 candidate `349d84508...`.
No release, workflow, registry, camera, shaders, terrain ownership, source
acquisition, tree/rock collider, pressure or physics changes. No actual
complete-game rendering here.

## Stage-by-stage coverage and limitations

These are source wiring/policy observations, not claims that each stage's
visual art is finished or that optional native paths ship by default.

| Stage | Actual vegetation source/placement policy | Next visual acceptance |
|---|---|---|
| Industrial tutorial | IndustrialCourse real graded industrial yard with exterior rocky/render-only earthworks and buildings, no meadow system. | Keep hardscape, only sparse authored cracks/verge plants if evidence supports it. |
| Irish Meadows | RegionalUplandLandscape / IrishMappedHabitat; authored rolling terrain has coherent material/plant habitat; optional actual mapped Irish GLO30 DSM and 2m national 2018 class with exact class-constrained woodland/hedges/open ground. Existing stable OpenGrass source blades and mapped population/prewarm, natural photographed morphology, pressure retention candidates held separately. | Native/Web full named route, low/upper/side source cells, valid hedges and actual no-pop near cohorts; no claim surveyed individual plants. |
| Highland Run | Authored regional landcover/normal/altitude masks and ground ecology; optional measured Highland source path uses HighlandSurveyEcology with actual plant likelihood/habitat/exposure masks for grass/heather/sub-tire clasts. | Native source-specific whole-route coverage; actual surveyed adapter excluded from active replacement terrain ownership until validated. |
| Dolomite Descent | Authored strata uses DolomiteAlpineLandscape below-treeline physical trees and sheltered scrub; optional native Schlern uses actual 2.5m DTM, 4.1m mapped RGB/CIR vegetation/canopy, forest groups and geology with independently seeded physical forest source and smaller cosmetic shrub pockets. No independent continuous OpenGrass ground-blade backend. | Correct this source root placement first; later local and broad actual lower meadows/forest understory, open carbonate shelves and no vegetation on bare escarpments. |
| Caldera / Kilauea | Authored radial caldera's optional CalderaBiomeScatter uses ash/scoria and deadwood in lower cool margins (>70m from lava, >1.35km from vent); actual optional Kilauea survey has separate ground/heat source. | No lush vegetation in active black lava/ash; only separately verified lawful habitat/imagery for actual cool lower margins, do not infer living flora from volcanic relief alone. |
| Swiss Alps | SwissLandmarks based on actual Swiss national 10m DTM and terrain-derived slope/altitude/snow category, not a measured plant landcover dataset. Physical forest sites below altitude bands with actual target clearance; existing grass ring has 6m cells, 37m accepted radius, actual water/GRASS/slope/building eligibility, 1,800 native/600 Web instance caps and atomic completed ring update. | Source bank coverage exists (below); still need source-confirmed species/landcover, stable root residency under 2m survey-patch detail changes and actual close/long route render checks. |
| Everest | Actual GLO30 source manifest range 5116.88–8736.64m, snow/ice/rock/scree material and snow effects; no grass/forest backend. | Correctly avoid lush/woody vegetation at these extreme elevations; focus on glacial materials, exposed rock, snow contact. |

## Schlern concrete source issue and correction

Original `DolomiteSurveyHabitat._author_alpine_scrub` checks actual
habitat green≥.52, canopy≤.65, true slope≥.83 and altitude≤2400m
at a cluster center on a 100m jittered grid. Individual shrub roots up
to 8m from the center checked original physical occupancy/slope but
not their own source vegetation/canopy/altitude. At a 4.10278m mapped
source texel this can visibly plant roots across source habitat boundaries.

New optional `--dolomite-survey-scrub-root-mask`; explicit negative
`--no-dolomite-survey-scrub-root-mask` wins, effective actual loaded
DolomiteSurveyTerrain and actual survey/art enablement required; Web
and missing/fallback sources fail closed. No registry/default changes.
Use the same original green/canopy/altitude thresholds at the exact
individual root, after existing clear/slope, all original RNG draws,
transform construction and original cosmetic occupation reservation.
The retained visual rows are an exact subset of the original, in
the same static cells/order, no new geometry, increase in budget or
camera-dependent generation. Keep all original occupancy seats including
rejected cosmetic roots; subsequent original shrub RNG and eligibility
remain exact. Existing physical macro/target planning precedes shrubs,
dense forest clearance explicitly skips tiny <.30m cosmetic occupancy,
and source shrub occupancy .13m is retained. No actual full-world
physics parity claim. Existing stream and near/far thresholds untouched;
no new dynamic root removal, but actual no-pop visible gate still required.

### Actual source fixture

`godot --headless --path godot --script res://tests/regional_vegetation_source_coverage_qa.gd -- --dolomite-survey --dolomite-survey-art --dolomite-survey-scrub-root-mask`

Actual original 11,296,321 measured Schlern DTM posts SHA
`f0e04ccfe62e95906a0f6c972e046a04a8847c435a381589518ffc2b25988b28`.
Actual existing imported RGB/CIR habitat RGBA bytes independently hash
`df1e1b604e5ac65772f5032dc64cc0b2c1b6d14114780cb36899d49cd791cfdd`,
matching manifest. Official Provincia Autonoma di Bolzano 2023 RGB/CIR
orthophoto CC BY 4.0, WFS ForestTypes/Geologic Unit CC0; existing NOTICE
and manifest retain provenance. No additional assets downloaded.

Original whole-map source scrub method with two explicit fixed clearance
**test fixtures** (not actual loaded scene object placement) planned 828
shrub roots. 45 failed the root-specific same original habitat constraints:
36 exceeded canopy .65, 9 green below .52, none above 2400m.
For example root [-2523.034,-176.569] actual 1333.081m, source green
.98431 and canopy .71373 was outside the intended canopy eligibility.
Optional filter keeps 783 exact original source packets across all eight
sectors [43,236,227,57,65,43,29,83]. All 830 original occupancy entries,
including the two test reservations, exact same and same order. No new
physical macro/target plan generation in the fixture; original source
construction order and unchanged occupancy establish the narrow design,
not proof of actual game physics. Actual positive/explicit negative/art
negative/Web fail-closed source eligibility checks pass. Exit0, no
script errors.

### Actual Swiss existing source-planner witness (unchanged code)

Using the original Swiss national DTM and exact original authored
four shallow bed definitions, no loaded collision/chunk world or
measured botanical map. Original grass mesh and native CPU planner,
no loaded building/target exclusions in this fixture.

| Site | Actual altitude at center | Actual source terrain kind | Native planned roots | Roots within ±6m pond radius |
|---|---:|---|---:|---:|
| East valley | 1496.82m | GRASS | 1800 | — |
| North valley | 1502.35m | GRASS | 1800 | — |
| West valley | 1985.01m | ICE | 0 | — |
| South valley | 1549.81m | GRASS | 1800 | — |
| East summit-view valley | 1673.16m | GRASS | 1800 | — |
| Southwest meadow | 1759.89m | GRASS | 1795 | — |
| Pond 0 | 2074.80m | WATER | 0 | 0 |
| Pond 1 | 2185.48m | WATER | 0 | 0 |
| Pond 2 | 1500.50m | WATER | 1563 | 848 |
| Pond 3 | 1543.51m | WATER | 1667 | 865 |
| True summit | 2840.79m | POWDER | 0 | — |

All actual planned roots in these eleven witnesses have zero wet or
non-GRASS roots. Therefore no source evidence that the lower two pond
banks are missing existing vegetation placement. The high-pond, icy
western source / powder summit exclusions are intentional current
terrain classification rather than a mandate to force green vegetation.
This is native source CPU planning only, not the Web density profile
execution or a visual/full-scene assertion. Swiss phenology and measured
vegetation data still need source research; its terrain-derived surface
classifier is not a real plant survey. Local ring caps and dynamic
2m source detail can still limit visible continuity.

## Future actual visible acceptance before merging or enabling

- Schlern strict same-scene/seed/source original and filter arms: actual
  existing macro tree/rock and target IDs, original physical shapes,
  actual occupancy, exact valid roots and source masks, no invalid
  scrub roots, same source owner and full gameplay traces. Sample low
  forest/meadow, exposed carbonate, middle boundary and every angular
  sector, not only crown or hero shot. Capture native close and broad
  frames with natural sun; verify no newly popping plants under actual
  camera movement and existing stream/LOD/cap budgets, budget/VRAM.
  Explicit negative and non-native fallback must keep original.
- Swiss actual native and Web lower ponds, both banks, lower villages,
  high ponds and summit, at both eye-level and broad drone views.
  Exercise actual survey-detail residency and tire route; count true
  wet/snow misplacements, root-seat and near cohort differences, root
  density at overlapping ring windows, actual native and Compatibility
  frame timing. Add a measured landcover/phenology adapter only after
  appropriate verified source is available. Preserve physical pond beds,
  colliders and current actual water entry/exit behavior.
- Other stages require actual source regions and camera/route coverage
  appropriate to their habitat. User's lush-meadow goal remains separate
  from this narrow correctness fix; no claim photorealistic completion.
No new hosted run or rendering in this branch.
