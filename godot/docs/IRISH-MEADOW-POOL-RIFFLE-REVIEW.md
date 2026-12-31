# Irish meadow pool/riffle brook — held source, opt-in

Exact base fb6aa0a400c1d9a4f9801d137b21b1570ca66ee5:
validated natural-bank/sediment runtime 335875f77eb4f17f5c32ca36defe426db833690c
plus test-only correct registry counts. Default OFF
`--irish-meadow-pool-riffle` / `--no-irish-meadow-pool-riffle`.
Requires rolling terrain and canonical natural banks; explicit negative
keeps the existing proven natural-bank widths and shoulders. No change
to pond outline, basin, water shader, first hill, scoring, forces,
camera, launch or target objectives.

## Why this change

Exact prior native run 53006389969 physically crossed all four
actual sites and native shader/particle/geometry checks passed,
but actual brook overhead diagnostic still resembled a uniform
road-like ribbon. Previous actual physical geometry test measured
source total width 5.60–8.96m (old symmetric 5.75–9.60m) and
1.51m maximum side asymmetry. This pass targets genuinely distinct
wider pools and narrower shallow riffle reaches, not just another
material revision.

The true signed planform curvature of the exact existing authored
meander and actual source longitudinal water-level gradient determine
pool width and narrowing. Broad nonperiodic localized reach pockets and
riffle envelopes are authored naturalistic shapes. Outside bends broaden
the main channel while the inside bend has a shallower broad bank shelf.
These are **not surveyed Irish river coordinates**, and no new source
dataset or route-conditioned adjustment is used. Water centerline,
longitudinal water level and .22m analytic center bed stay exact.
Existing source collision terrain, canonical water query, native/Web
brook mesh and conservative wet tile LOD all share the same side width
functions. No water-specific collision bodies, impulses or drag changes.

Independent analytic readback from the actual source water curve and
water-level formula (not physical mesh qualification) predicted
4.50–10.27m complete channel widths over x116–792, side asymmetry
up to2.63m and max half-width derivative .093m/m. Actual sampled
collision wet footprint, wet coverage and bank gradients are still
independent gates; do not infer physical/visual acceptance from those
predictions.

## Qualification

Pure actual engine fixture
`res://tests/irish_meadow_pool_riffle_profile_qa.gd` runs both profile
arms and validates startup positive/negative, protected opening/source
and pond masks, unchanged analytic center bed/level, actual 2m physical
collision water continuity, actual varying wet breadth, exact wet visual
LOD coverage and real bank grade. Follow with original four physical
Free Exploration crossings (normal real placement/launch, no steering)
and matched native water/shoreline inspection. True water motion and
scene visual acceptance are separate. Bank vegetation/material blending,
visible realistic shallow flow, smaller ripples and embedded shore
objects remain additional art lanes. No workflow activation until
separate review.
