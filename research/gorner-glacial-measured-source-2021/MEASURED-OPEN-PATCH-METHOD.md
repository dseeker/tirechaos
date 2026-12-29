# Held actual Gorner glacier source patch, 2021

Actual airborne LiDAR DSM source: Federal Office of Topography swisstopo,
2021 tile 2628-1090, 0.5 m grid, Swiss LV95 / LN02. © swisstopo. Terms allow
commercial reuse with source reference
https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices .
Original exact source SHA-256 9d25bbe63d91771c3bcd84271511e5e7ac3b1d70370cdd22db957c80dfd9440f.
The 2020/2023 aerial RGB references are not simultaneous, not texture UV,
and not albedo. Both show genuine glacier ice patterns. No source PBR.

The exact 200×200 m source crop LV95 x2628050–2628250/y1090750–1090950
contains 400² actual 0.5 m posts, none missing. Post centers span 199.5 m,
with original 30.98 m vertical relief. Real 1 m/unit scale, horizontal
origin at first source post, vertical datum shift −2460m only. Mesh is
open terrain, not a detached loose object, no cap/underside.

Two compact source-only glTF binary meshes preserve actual retained source
elevations and use derived measured-source normals:
- 1m interior LOD: 41,992 vertices, 82,386 tris, 1,998,196 B.
  0.200m P95/1.540m maximum original source post interpolation error.
- 2m interior LOD: 11,793 vertices, 21,988 tris, 548,648 B.
  0.447m P95/2.600m maximum original source post interpolation error.
Every mesh retains all 1,596 identical 0.5m actual source perimeter posts.
Internal regular triangulation, shared edge fan only where coarse interior
meets full-resolution boundary, center derived from original source triangles.
Both exact boundary height error zero, identical boundary digest, edges
incidence one only on perimeter and two internal, positive-Y winding;
no missing/malformed source samples. Independent actual GLB decode verifies
retained measured heights, exact boundaries and nondegenerate topology.
Full near .5m source mesh would be 318,402 triangles; higher LODs are for
mid/far viewing, not near tire collision. Absolute max errors matter.

## Future visual-only integration (not implemented)

This is genuine *Swiss Gorner* ice detail/analogue, not measured Everest
or current game's Swiss geographic mountain. Do not silently flatten,
scale, tile, or attach a whole alternate mountain to existing macro terrain.
A safe first runtime review would use physically measured residual relief
as normal/parallax material detail only where genuine stage ice/snow
classification supports it, with nonrepeating bounded source samples,
preserved metric scales and a continuous blend to zero at coverage/patch
edges. Keep the existing actual geographical macro terrain and all
collision/scoring/target physics unchanged. Record source weights and
measured actual near native art; never claim actual geometry from a
normal texture. A true visual-only mesh would misrepresent tire contact
if high relief crosses original collider, so do not simply overlay this
1–3m geometry over traversable terrain. Detached scenic source patches
may be diagnostic only; any later physical geometry use needs separate
collider/seat/route tests, actual source class and smooth macro boundary
qualification, reversible flag, independent native/Web checks. Do not
ship or enable this candidate. This is measured crevasse/snow microrelief
and an analogue, not a solution to kilometer-scale Everest or Dolomite
cliff geometry.
