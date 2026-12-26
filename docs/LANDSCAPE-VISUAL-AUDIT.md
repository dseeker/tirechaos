# Landscape visual audit — 25 Dec 2026

Seven environments, fourteen actual game frames, wide and tire-scale. Career source: development checkpoint 6b9599eb0dfe202a9f3564b624eb35e56bf92a65; tutorial source separate 2ea3d1d. Native software OpenGL Compatibility, photometric units disabled for the Compatibility test; HUD hidden and camera composed for inspection, not fictional gameplay. Does not validate Forward+ discrete GPU effects or performance. The report and contact sheet have been shared with Dan.

## Priority 0: repair the visual foundation

- Far ring: RegionalTerrainStream extends the *playable* profile beyond the boundary by 1.28 km; the Caldera radial quadratic basin altitude rises without bound, producing an artificial U-shaped horizon. Use a bounded, edge-continuous scenic-only continuation with individually authored ridges and valleys, no changes to playable heights, physics, or scores. Ensure land-cover color and aerial perspective remain continuous.
- Exposure: Dolomite and Everest highlight detail is almost completely lost in Compatibility frames. Work from actual sky and material values, neutral per-biome light and ambient calibration, proper highlight rolloff. Verify native Forward+ separately. Avoid relying on color grading, bloom, lens effects, or white fog to mask terrain problems.
- Terrain relief: physical local geometry for traversable bumps, rock banks, exposed strata, erosion and scarps; detail normals, height, roughness and texture macro/micro scale; no mere polygon-count target. Preserve accessible catchments and contact parity.
- Living world: ecology and assets must be biome- and elevation-specific. Grounding, varied sizes, believable contact shadows, foliage, wildlife, water, snow/lava effects and tire interaction. Scan license provenance on every added asset.

## Environment-specific work

| Environment | Current observed deficit | Required changes |
|---|---|---|
| Industrial tutorial | Simple geometric gantries, flat concrete, clean signage, sparse quarry | Weathered gantries, containers, chipped paint/rust, slab seams, gravel, dust and soft grounded shadows; premium tutorial overlay |
| Irish Meadows | Flat green carpet, pale horizon wall, toy-like farm props | Low rolling ridges, hedgerows/trees, layered pasture, varied grass/moss/soil and embedded stones; lifelike farm assets and soil tracks |
| Highland | Repetitive dark patches, pale distant shell, uniform slopes | Heather, peat, wet exposed rock, erosion/drainage and overcast low mist; km route preserved |
| Dolomite | Severe white clipping, generic texture grain rather than geology | Per-biome exposure, sharp limestone strata, talus, rocky ridges, 360° open drainage; scanned PBR/stratified physical relief |
| Caldera | Rounded banded cliffs, beige outer ring, uniform brown ground, tiled bright lava | Real irregular dark basalt scarps and outcrops, rough ʻaʻā, ash/scoria, oxidized crust, lava tubes, grounded talus, calibrated daylight/haze, living lava and discrete vent plumes |
| Swiss Alps | More recognizable survey relief, smooth local and pale green distant band; shallow snow texture | Surveyed 2m geometry/clipmap, snow depth and tracks, rock exposure, altitudinal forests, lifts, ponds and distant valleys/villages; local ground geometry and snow effects |
| Everest | White-clipped terrain, no legible snow/rock detail at launch | Snow exposure correction, survey cliffs/couloirs/glacier features, spindrift, snow compaction, avalanche and stable cinematics; prove kilometer routes and giant drops |

## Caldera flagship integration (in progress)

Shared horizon repair; measured rugged height/collision; scanned CC0 rock faces and physically seated meshes; optional Terrain3D far clipmap with local exact physical terrain; volcanic sparse scatter and scorched margins; calibrated photo sky and world-anchored plumes; localized native volumetric eroded arch with collision and deterministic fallback. Each is an independent workstream, not a released feature. Combine only after matched native captures, real natural routes, hazard/score parity, browser fallback and actual Forward+ acceptance. Reference geology: [NPS lava flows](https://www.nps.gov/subjects/volcanoes/lava-flows.htm), [USGS Kīlauea rim](https://www.usgs.gov/media/images/aerial-view-eastern-half-kilauea-summit-caldera), [USGS post-collapse lidar DEM](https://www.usgs.gov/data/digital-elevation-model-klauea-volcano-hawaii-based-july-2019-airborne-lidar-surveys). Use real surveyed scenic reference if suitable, not invented claims of precise reproduction.

## Art acceptance

For each environment capture matched launch wide, tire-height close, actual downhill route and impact/environment transition. Record exact commit, renderer, quality, resolution, active tech and device. No synthetic reference image passed off as game capture. Distinct terrain silhouette, no obvious tiling/skyline shell, highlight retention, material variety, anatomically plausible assets, grounded contact, stable shadows and anti-aliasing; actual GPU performance and playable browser experience, physical routes, genuine impacts and score/regression must all be checked. Do not equate asset import, unit assertions or native software stills with AAA approval.

### Survey source discovery
USGS factsheet confirms the 2019 Kīlauea airborne lidar bare-earth 1 m DEM is CC0 (DOI 10.5066/P9F1ZU8O). Direct metadata download was not accessible from the build environment (HTTP 403). NOAA's public 2018–2020 Big Island 1 m DEM tile index covers only three edge tiles in our 8 km summit bounding box, not the crater itself. The public TNM 1 m product query lists seven older/coastal-project tiles overlapping the bounding box; their footprint does not establish full crater coverage. Do not label the current game volcano as a surveyed recreation. Preserve the measured, authored playable geology while obtaining a verified small actual source crop for a subsequent visual reference pass. Sources: https://www.usgs.gov/data/digital-elevation-model-klauea-volcano-hawaii-based-july-2019-airborne-lidar-surveys and https://chs.coast.noaa.gov/htdata/raster5/elevation/HI_Big_Island_DEM_2018_9636/.
