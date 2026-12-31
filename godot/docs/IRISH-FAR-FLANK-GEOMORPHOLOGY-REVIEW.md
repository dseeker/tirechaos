# Irish far/flank geomorphology — held source, opt-in

Exact proposed parent 335875f77eb4f17f5c32ca36defe426db833690c
(rolling meadows, canonical bank trial and sediment art). Default OFF
`--irish-far-geomorphology` / `--no-irish-far-geomorphology`.
Requires rolling meadow terrain. No release or GPU quality claim.

## Why this change

Earlier whole-map geometry was physically varied, but actual native
far-hills frame revealed similar wave-like hills with an almost
uniform meadow silhouette. Actual 140m sectors around x940 and
x1130 exhibited 15–25m relief; merely adding larger periodic bumps
would worsen the repetition. In the new optional lateral and lower
landscape regions, replace the previous repeated authored rolling
field with shaped nonperiodic terrain from the existing reference.

The exact existing licensed `wicklow_reference.tres` is derived from
Copernicus GLO30 N53 W007, see assets/elevation/reference-manifest.json
and NOTICES.txt. Its input geographic horizontal reference is already
adapted at 8 source metres per game metre; this candidate further
remaps its x/z sample coordinates (.76/.90), uses two weighted
source-elevation blur differences (24→105m, 8→42m in the adapted
coordinate grid) and bounded vertical scale .11/.08. This is
source-derived relative geomorphology, not Irish 1m LiDAR survey,
not actual field boundaries or exact place reconstruction. Sparse
distinct oblique authored glacial-style knolls and shallow hollow
lobes provide varied regional silhouettes; these are explicitly
authored local forms, not surveyed features or path-conditioned rails.

The 8m cache stores precisely 21,901 source-derived scalar posts
for the existing 1,440×960m map, built only with explicit positive.
Existing actual base/collision render geometry and authoritative
2m physical height remain unchanged in method. Cached bilinear
shape prevents repeated multi-sample raster reads for each
collision/render post; startup bake timing will be measured.

## Protected geometry and pending tests

The mask leaves x≤840, |z|≤220 exact, covering the whole opening,
central continuation and all active physical pond/brook geometry
(including existing shoulders). Flanks transition only from x180
and z±220 outward; larger far meadow region transitions after x840.
Full physical outer boundaries return exactly to existing profile
across a broad taper, retaining exact terrain/apron edge samples.
No change to physics, scoring, camera, contact or target objectives.

Pure engine fixture `res://tests/irish_far_geomorphology_profile_qa.gd`
compares actual startup positive/negative with both profile arms,
whole-map 8m samples, actual 2m collision longitudinal lines,
the entire protected central region, every sampled pond/brook
water mask and bed, exact opening and physical border. Follow
with actual independent Free Exploration far/side physical routes,
all standard first-run and water gates, matched far/side native
environment shots and editorial review. No hosted activation until
separately approved.
