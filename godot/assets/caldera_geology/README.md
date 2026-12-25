# Audited volcanic outcrop source assets
Genuine natural rock photogrammetry from Poly Haven, [CC0](https://polyhaven.com/license).
These are material-dressed natural rock scans, not claims of actual
geologically verified basalt from a named volcano.
 
- [Rock Face 01](https://polyhaven.com/a/rock_face_01) — Dario Barresi.
  Originally 20,174 triangles; optimized to 7,199, original 2K PBR textures.
  `models/caldera_crag_a.glb`.
- [Rock Face 02](https://polyhaven.com/a/rock_face_02) — Dario Barresi / Rico Cilliers.
  Originally 29,566 triangles; optimized to 6,799, original 2K PBR textures.
  `models/caldera_crag_b.glb`.
- [Rock 07](https://polyhaven.com/a/rock_07) — Jenelle van Heerden.
  Originally 14,844 triangles in downloaded glTF; optimized to 4,000 with
  original 1K PBR textures. `models/caldera_angular_stone.glb`.
 
All downloaded glTF, bin and PBR map bytes were checked against provider API
MD5. The full source URL, byte length and MD5 table is in
[source-hashes.json](source-hashes.json). Blender 4.3.2 decimation retained
source silhouettes and UVs, no invented photographic textures. GLB packing
retains source material normal/roughness/AO channels (original ARM).
 
Existing Boulder 01 and Mountainside scans may also be reused as documented
in [ASSET-SOURCES](../ASSET-SOURCES.md). Geological art direction referenced
[NPS volcanic flow examples](https://www.nps.gov/subjects/volcanoes/lava-flows.htm)
and [USGS Halemaʻumaʻu crater field photograph](https://www.usgs.gov/media/images/october-1-2026-view-crater-floor-and-vent-complex-kilauea-summit):
rough irregular ʻaʻā rubble contrasted with smoother cooled crust and
distinct fractured ledges. No scenery photograph is used in the scene.
