# Caldera lava surface art (opt-in, visual-only)

Enable `--caldera-eroded --caldera-lava-art`; a separately optional `--caldera-lava-art-refined` adds sealed curved fissures and a cooled nonemissive dry-bank color/normal/roughness transition. Default existing materials unchanged. No terrain displacement, hazard SDF, heat/drag, collision, tire force, scoring, target, progression or physical terminal changes. This is expressive shader art, not a thermodynamic fluid simulator or measured real eruption temperature. Existing localized smoke, molten spray and atmosphere retain their actual source positions; optional ambient cadence only is reduced. Contact splash, charring, heat, warning and smoke physics-time inputs are unchanged.

## Material and geographic field

Both desktop mountain and GLES3/Web terrain use the same integer-hashed world-space animated crust. Nonperiodic jittered plates advect at ~0.09–0.28m/s in local visual flow directions: convective swirl in all five existing pools, outward in feeders and tangent-biased in fissures. Multi-scale warp and thermal opening fields form cool crust, hot cracks and rare local bubble crowns. No added fluid body or tire force. Antialias fissure width by measured world-space pixel footprint; reduce subpixel radiant area instead of making distant cracks bright continuous sheets. Actual licensed [Dark Rock](https://polyhaven.com/a/dark_rock) existing 2.421m photographic albedo, GL normals and roughness scan is reused for crust, no new imports/samplers or licensing dependency. Emission temperature-dependent red/orange ratios and artistic energy are bounded separately per physical desktop and normalized GLSL fallback. Existing physical SDF is never edited. Ring interior SDF legitimately saturates at -0.04; candidate visual mask feather is narrower and thermal core derives only from existing ring width while requiring original negative SDF. No new hazard area.

Refinement: extra subplate-scale nonperiodic warp curves the fractures; an independent seal field darkens interruptions, suppressing the polygon-wide glow. Correct rotated scan tangent normal orientation. Existing dry terrain near the exact SDF gets a bounded irregular nonemissive cooled crust blend at positive SDF (maximum2.38m). That dry-only branch never writes emission. No geometry modifications or invisible hazards.

## Verified first candidate native survey

Exact source `8511ce72dedb79e41045aa4935f94c8f215ca466`, base `03f5f1387db4affd7acfd747aba707c399e047f7`. Godot 4.8 actual `descent_next_gen.tscn` live READY world, 640×360 GLES3 native Mesa llvmpipe. Physical light units and TAA temporarily disabled for normalized Compatibility/Web fallback, restored after. Native 19/19 frame saves: nine matched pairs at eight compass sectors plus actual central pool, same camera pose and surface clock8; an extra candidate clock14 same pose proves animated surface. These are environment inspections, not claimed played trajectories or hardware FPS. Existing ambient VFX state is not re-simulated per paired screenshot; the material alone is toggled, actual VFX cadence separately verified by legal run. No shader compile errors; two GL texture leak warnings at shutdown (173kB combined, unknown cause). All physical geography untouched.

Actual screenshot-derived red glow (red>150, R-G>40, R-B>65) central pool 18.187%→7.234%, clip≥250 any channel13.466%→3.833%; east fissure glow8.705%→1.842%; north lower fissure5.156%→0.0382%. All nine matched poses have lower red-glow and clipping fractions (some zeros, not absence of all visible glow). Same candidate clock8→14 changed 51.477% of central-pool viewport pixels by total absolute RGB sum>15, evidence of time-varying scene/shader (smoke can also move). First pass retains some overly geometric glowing plate boundaries and sharp thermal stripe edges; refinement targets these specifically, no claim of AAA photoreal finish.

## Full geographic numerical audit

Godot actual authored eroded terrain SDF, 4,074 hazard posts covering every one of five pools (360 each), three feeders (240 each), three fissure families (519/513/522), all eight compass bearings. First candidate 10/10 checks; near mean hot-mask4.772%, far2.617%, cool crust89.323%, strong glow4.909%, rare bubble0.147%, temporal field changes at65.390% of points. CPU mirror of actual identical integer-hashed field, not GPU pixels. No manufactured safe-land hazard. Refined field is measured using the same actual posts and additional real positive SDF bank samples.

```
godot --headless --path godot --script res://tests/caldera_lava_art_qa.gd -- --caldera-eroded --caldera-lava-art
# add --caldera-lava-art-refined for refined entire map / dry margins
```

## Genuine heat/contact and natural terminal parity

```
godot --headless --path godot --fixed-fps 120 --script res://tests/caldera_lava_art_motion_qa.gd -- --caldera-eroded --caldera-expedition-targets --caldera-lithofacies --low-quality --capture-mode
# repeat with --caldera-lava-art and again with both lava flags
```
The fixture seeds only prior-stage eligibility; aims the legal earned Performance Car tire using normal slider towards actual fixed field generator B3-EXP-00-02. Real solver contacts and heat, no forced positions or injected hits. Original and first candidate before executor reset were both 9/9 with identical actual physical+thermal JSON: path102.410645m, score351, genuine equipment hit, lava488 sampled positions and heat487 ticks, peak/final heat4.058333s, overheat while still moving, Jolt height ray error0.000003624m, 19 actual tire splash events, 102 smoke emissions, fully charred, same physical terminal position `[37.195648,749.123535,4.064291]`, sustained supported rest2.0083s, drift0.003713m. Cosmetic-only ambient bursts10→5, pool32. These results are rerun/rearchived on recovered source below.

## Future separate real-volcanic geography

USGS Mosbrucker/Zoeller/Ramsey 2020 [July2019 Kīlauea airborne lidar](https://www.usgs.gov/data/digital-elevation-model-klauea-volcano-hawaii-based-july-2019-airborne-lidar-surveys), DOI [10.5066/P9F1ZU8O](https://doi.org/10.5066/P9F1ZU8O), explicit CC0 1.0, 1m bare-earth GeoTIFF over 567km² summit/whole East Rift and actual collapsed crater. ScienceBase metadata endpoint returned HTTP403 from cloud; no full DEM acquired. NOAA [1m Hawaii island dataset tile index](https://chs.coast.noaa.gov/htdata/raster5/elevation/HI_Big_Island_DEM_2018_9636/) independently downloaded and inspected 8,629 actual records, original EPSG6635. It has a deliberate local coverage gap: official [Kīlauea summit](https://www.usgs.gov/volcanoes/kilauea) coordinates (19.421,-155.287) had no index tile in ~6km box, nearest ~3.85km and only four within4km, so global island description does not establish summit coverage. USGS National Map metadata lists 7 nearby 1m COGs but actual summit pixel queries returned no value; not suitable without verifying the dedicated survey. OpenTopography July2018 0.5m active eruption data has no provided use license; do not redistribute until license confirmed. USGS [2020–21 actual eruption data](https://doi.org/10.5066/P1IHM3GT) includes DEMs, orthomosaics and mobile incandescent areas/vent shapefiles, useful references; DOI license subsequently verified below, file access/coverage still pending. A separate real geography pilot should crop known licensed summit/rift survey and preserve metre scale/elevation/epoch, not silently replace this tested fictional Caldera's physical geometry or hazards.

### Recovered final refinement evidence

Actual post-reset first+refined coverage passes 10/10 and 12/12. Same 4,074 authoritative hazard posts, refined mean hot mask3.106% versus first4.772%, strong glow2.676% versus4.909%, far mean1.807% versus2.617%, temporal change65.783% of posts. Added 9,473 actual positive-SDF queries within 2.4m, 4,979 varied blends; 3,587 real dry sample positions beyond2.4m have zero bank weight, all actual negative hazard positions also bank zero. Refined visible emission is strictly zero for nonnegative SDF. No new physical geometry or hazard.

Actual three-mode legal career runs recovered and repeated, baseline/first/refined 9/9 each, all **identical actual thermal and physical terminal JSON** as stated above. Independent equality and visual cadence assertions both pass. 27 actual gameplay checks + 2 comparisons +22 full-coverage checks =51 checks. Complete raw traces retained. Real terrain Jolt contact, actual overheat while moving, sustained rest and score survive both opt-ins.

Exact actual final native source `59060c5d669f9c0a12e923d173fe37df0628bb2f`. Four matched first-versus-refined poses at crater, east, northwest, southeast; plus additional same-pose refined clock14 frame: 9/9 frame saves, no compile errors. Same normalized Compatibility native renderer and exact camera/time as first; 3/4 recovered first-pass images byte-identical by pixels to earlier image captures, crater small scene variation mean absolute RGB .726 (moving smoke). The refinement visibly reduces the regular polygon network to curved interrupted fractures; dry dark stone transitions into surrounding terrain. Still stylized simplified 3D terrain and not physical lava flow or final AAA realism. Real native Vulkan/Forward+ GPU visual/performance acceptance remains separate.

| Actual matched pose | Original→first→refined red-glow fraction | Original→first→refined clip≥250 |
|---|---:|---:|
| crater | 18.187%→7.242%→5.093% | 13.466%→3.863%→2.289% |
| east | 8.705%→1.842%→1.115% | 3.679%→0.549%→0.231% |
| northwest | 7.035%→4.941%→3.349% | 4.753%→2.456%→1.411% |
| southeast | 2.131%→0.938%→0.407% | .459%→.180%→.021% |

Refined clock8→14 changed 49.664% viewport pixels by total absolute RGB sum>15. Metrics apply to actual viewport, not a pure lava mask or a GPU benchmark. All 28 native captures across two passes are independent actual saved frames.

The 2020–21 USGS eruption dataset's license is additionally confirmed **CC0 1.0** directly by [DataCite DOI metadata](https://api.datacite.org/dois/10.5066/P1IHM3GT) (as is [the 2019 dedicated summit survey](https://api.datacite.org/dois/10.5066/P9F1ZU8O)). The direct file service remained inaccessible in this environment, so no terrain raster or eruption image has been downloaded or used. NOAA/3DEP data coverage gap was checked using real official index and actual pixels; not a viable summit substitute. Retain the tested fictional geography unless a separate fully licensed/verified survey pilot succeeds.
