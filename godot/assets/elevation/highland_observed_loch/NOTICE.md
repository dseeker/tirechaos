# Highland observed loch (opt-in native trial)

Contains OS data © Crown copyright and database right 2026 (OS OpenMap Local NN SurfaceWater_Area, October 2026, Open Government Licence v3). Also uses Scottish Public Sector LiDAR © Scottish Government/SEPA/Scottish Water, phase I (OGL v3), and NatureScot / Space Intelligence Habitat and Land Cover Map Scotland 2024 (OGL v3). Full sources and exact checksums in manifest. https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/

The derivative keeps only 1m cells whose four original source posts lie within the named connected flat ±0.20m elevation component, and whose 25 independent quarter-step polygon witnesses are within the official OS lake/river polygon. It excludes the rising river; it is a conservative digital shoreline, not surveyed shoreline precision or bathymetry. Surface altitude is the upper representative observation (86.86m, game y16.86). No terrain is carved; actual collider remains the prior DTM. Open-water appearance uses the scene BRDF and sky without inventing optical depth. Existing wet contact/skip/splash is a game response over that surface, not a physical hydrological model.

Native `--highland-survey --highland-observed-loch` only; no Web/default change. Physically unmodified dry routes and actual legal shore launch evidence are required before promotion.
