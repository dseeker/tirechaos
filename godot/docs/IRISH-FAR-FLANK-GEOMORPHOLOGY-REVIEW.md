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

## Exact source and visual reference evidence

Existing adapted resource SHA-256 verified locally:
`0fbfd09ea5538ae6824b8b7bad8d5aef0f7dd81685b8d3b94f076913d7883a7`.
The tracked manifest records raw tile SHA-256
`01e5d24fc82315198ffda3a0317633616038c7e4c253cfbb96504313a1d00d5f`,
center latitude/longitude 53.13, −6.2365, downhill sampling azimuth 135°,
and source URL:
https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N53_00_W007_00_DEM/Copernicus_DSM_COG_10_N53_00_W007_00_DEM.tif.
No new tile fetched for this pass; the existing tracked adapted resource
was read and verified. Source metadata and attribution:
[public AWS dataset](https://registry.opendata.aws/copernicus-dem/),
[Copernicus DSM description](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM),
[license](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf)
and existing `assets/elevation/NOTICES.txt`. Existing source is a
digital surface model, not ground-only lidar.

Reference photographs are inspection targets only, **not shipped game
assets**. For sharing any comparison photo retain creator/credit,
license link, and distinguish real reference from actual game capture:

- [Irish countryside, Dingle peninsula](https://commons.wikimedia.org/wiki/File:Irish_countryside_in_the_Dingle_peninsula.jpg) (Einaz80, CC BY-SA 4.0): layered asymmetric hill silhouettes and irregular visible field/hedge parcels, not rows of similar waves.
- [Sorrel Hill from Lugnagun](https://commons.wikimedia.org/wiki/File:Sorrel_Hill_from_Lugnagun.jpg) (2ManyCats4Me, CC0): relative local ridge/hollow landscape, distinct geographic elevations.
- [Scarr Mountain, Wicklow](https://commons.wikimedia.org/wiki/File:Scarr_Mountain,_Wicklow.jpg) (Eric Barnes, CC BY 2.0): hierarchy of slopes and lowland basin.
- [Irises on the banks of Deenagh River](https://commons.wikimedia.org/wiki/File:Irises_on_the_banks_of_Deenagh_River,_Killarney_-_geograph.org.uk_-_5944033.jpg) (Humphrey Bolton, CC BY-SA 2.0): lowland riparian vegetation and dark pools.
- [Sallys Gap Wicklow Mountains National Park Stream](https://commons.wikimedia.org/wiki/File:Sallys_Gap_Wicklow_Mountains_National_Park_Stream.jpg) (Jonjobaker, CC BY-SA 4.0): rocky irregular shallow channel, wet/dry material differences. The long exposure is not a literal particle target.

Earlier actual sediment-water CPU Vulkan render across all eight whole
map views was visually rejected: Ready lacked layered contours and field
scale; opening-wide and low flank looked sparse; three ponds were
isolated faint patches/ovals; brook was a uniform reflective ribbon;
far hills resembled similar waves. Natural bank terrain and nonperiodic
source geomorphology target the geometric deficiencies only. Distinct
habitat mosaics, local wet bank vegetation, terrain material micro-relief,
water optical density, cinematic camera and physical render review are
separate acceptance gates. No photographic similarity score is implied.
