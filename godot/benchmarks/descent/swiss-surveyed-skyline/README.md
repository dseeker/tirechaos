# Optional genuine surveyed Alpine exterior skyline
`--swiss-surveyed-skyline` only; no reachable gameplay structures.
Source: © swisstopo, swissBUILDINGS3D 3.0 Beta, 2022 tile1197-33,
[Official product](https://www.swisstopo.admin.ch/en/landscape-model-swissbuildings3d-3-0-beta)
and [Official OGD terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices).
Exact 4.126MB original GDB zip SHA25690a0f8f7bf317ad7e4f7e6e17fc8d9caea6f0564243dabafb98f31e1b9ee8269
matches official STAC multihash. Original GDB layers separated floors, walls,
roofs are actual surveyed 3D TINs; the compact binary stores exact source
vertices mapped to the existing game LV95 anchor, not arbitrary synthetic houses.
Source colors are unavailable; authored neutral palette only.
Original source buildings entirely outside the southern playable boundary.

Of621 records with matched original wall/roof/floor components, 162 are seated
under conservative constraints: all original floor samples within1m of
displayed coarse terrain after uniform vertical offset <=8m; rejected459
rather than inventing raised foundations or floating buildings. Actual
17,192 emitted non-degenerate triangles, all original roof/wall shapes,
12 material batches, nearest accepted physical-map boundary771.382m.
No source terrain vertex, existing building, pond, target, ID, score, or
collision changed. Exact geospatial XY geometry retained, vertical seating
offsets explicitly compensate coarser existing 160m surrounding display DEM.
This is not a perfectly surveyed absolute elevation representation.
Actual roof visibility from existing in-bounds scene positions with eye18m:
Talwiese98, Bergwinkel131, true summit2; source ridges genuinely obstruct
other positions. No artificial terrain clearance.
Actual comprehensive geometry/visibility QA6/6.

## Near building source research — rejected for close replacement
Three real original CC-BY4.0 artist uploads verified using original public
Sketchfab per-model license metadata and downloaded from public Objaverse
archival GLBs. See `scan-source-license-research.json` for credit/source URLs,
archive hashes and exact license evidence. Original preview images looked
substantially richer than our primitives, but actual archived model texture
atlases are all only 1024², including whole surrounding terrain, with
unlit baked lighting. Actual original-geometry UV orthographic raster of
barn/Glarus building crop shows visible coarse photographic pixels, holes,
baked dark lighting and surrounding vegetation in close surfaces. Not a
near photoreal source step-change. No source mesh/texture adopted into game
or copied to repository. Better to obtain higher-resolution original
authorized artist downloads or professionally authored clean PBR architecture
in future, retaining genuine collider agreement. Two Ballenberg institutional
photogrammetry models are not downloadable and lacked CC redistributable
license in original metadata, excluded entirely.

For the actual archival source evidence, download only the individually
licensed GLB URLs in the research JSON (matching listed SHA256) into a
local directory, then run `python tools/project_scan_evidence.py DIRECTORY`
from this benchmark folder with NumPy, Pillow and C++17 g++ available. This
rasterizes original UV-mapped triangles after documented building crops,
nearest-source texture sampling and orthographic z-buffer. No model content
is generated, redrawn or substituted. Audit only, not a production asset.

## Actual native skyline A/B
800x450 native Godot Compatibility software llvmpipe. Both sides use exactly
the same physical stage and survey-derived target at (177.3714,578.3878,6800.478)
relative world coordinates. Talwiese eye(2096,567.8099,4496) with normal
gameplay FOV55° and detail FOV27°; Bergwinkel eye(3920,691.1643,1080) FOV25°.
Actual native proper visible mesh count12 batches/17,192 emitted source
triangles, one-time stage construction251.089ms (headless189.206ms), not
a GPU or frame-rate benchmark. All six captures saved, no shader errors,
temporary normalized-light audit setting restored.
The actual survey town now replaces empty distant ground with a coherent
small distant cluster, visually inspectable even at normal gameplay FOV.
Its effect remains appropriately small: 266 pixels (0.074%) changed by
>12/255 in normal-FOV Talwiese, 1,205 (0.335%) at detail zoom, 152 (0.042%)
for distant Bergwinkel. This is measured visible extent, not photoreal score.
No claim of a near-environment AAA step-change. The older base still has a
bright clipped sky facing the sun and schematic nearby village terrain.
Future better source-grounded completeness: add genuine higher-resolution
SwissALTI3D exterior survey patch under the same official town, with verified
seams to existing 160m far ring, then accept more real source buildings
without compensatory offsets. Do not fabricate outer terrain or add
playable collision.
