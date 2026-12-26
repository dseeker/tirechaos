# Whole Swiss map: genuine source coverage, native neighborhood witness

**The provider has complete source coverage. The game has not yet imported
or rendered the complete high-resolution map.** This is an isolated source
catalog and detached collision fixture, not a scenery release or a claim of
photorealistic acceptance.

## Survey extent and existing source

| Layer | Actual status |
|---|---|
| Playable LV95 extent | E 2,776,000–2,786,240 / N 1,185,760–1,196,000, 10.24 km square (104.8576 km²) |
| Geography | +X east, +Z south; EPSG:2056 LV95; source vertical EPSG:5728 LN02 orthometric metres; established world datum 1,000 m, no exaggeration |
| Existing map base | Actual 2023 swissALTI3D 2 m source, sampled to exact 1,025² 10 m triangle posts |
| Existing verified native physical archive | All 256 640 m chunks with actual 2 m source, 26,224,641 unique source posts, 26,237,764-byte canonical archive; prior default 42-chunk pilot, full native opt-in |
| Existing source imagery | All 121 official 2022 SWISSIMAGE 2 m files previously verified; current desktop macro 2,048 px = 5 m/px, Web macro 1,024 px = 10 m/px |
| Existing distinct 0.5 m experiments | Two 160 m square alternative microtiles (50,39) and (53,38); union 0.0512 km² = **0.04883%**, one active at a time; no full-mountain 0.5 m art |
| **New official high-detail catalog audit** | All **144** native 0.5 m DTM source files (including interpolation halo), all **121** native 10 cm imagery source files, exact published item IDs/URLs/SHA-256; no missing required catalog tiles |
| Broad geographic horizon | Prior actual 40 m visual-only GLO30 exterior source outside playable survey extent, not physical terrain |

The exact existing pinned 144 DTM 2 m and 121 photo 2 m asset URLs and raw
checksums match the current official pinned-year catalog records **144/144 and
121/121**. Metadata verified across three paged catalog responses per dataset.
This is availability for the pinned editions, not a claim that every finest
raster was downloaded. ©swisstopo; [open-data terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices),
[swissALTI3D](https://www.swisstopo.admin.ch/en/height-model-swissalti3d),
[SWISSIMAGE](https://www.swisstopo.admin.ch/en/orthoimage-swissimage-10).

## Deterministic complete coverage index

Directory assets/elevation/swiss/source_coverage/ stores original official tile IDs,
native/2 m resolution, exact raw SHA-256, bounds, original provider URLs,
and deterministic 64×64 = 4,096 microtile dependency records.

* Catalog SHA-256: 7202939827508211bd3bfc5b89b091a091e559706471c4c89ea359f7a2b4c96d.
* Dependency index SHA-256: ba37785ba59d5db39cde89872cd77176e9aabf351280589e58d6e8c49a36b8f8.
* Actual 0.5 m DTM pixel-centered queries require 2,601 one-file, 1,326
  two-file, 169 four-file neighborhoods; actual photo area crop needs 3,136
  one-file, 896 two-file, 64 four-file neighborhoods.
* DTM aligned vertices are the mean of four true 0.5 m source pixel-center
  elevation values; include the ±0.25 m raster halo, never clamp an absent
  adjacent source tile. Photo pixel-area crop is half-open and uses exact
  original pixels at 10 cm. Per-stage official native source acquisition
  can now select any microtile without discovering assets at runtime.
* Existing 2 m archive coverage is distinct from this 0.5 m catalog and
  physically approved runtime coverage. No new source content enters main,
  stage, Web or next-polish from this review branch.

## Actual bounded extension and collision result

Only adjacent E2785-1189 was additionally acquired: actual 2023 0.5 m DTM
17,308,549 bytes and actual 2022 10 cm orthophoto 47,375,713 bytes =
64,684,262 new bytes, published SHA-256 checked before decode. Reused the
previous genuine E2784-1189 source pair. Three consecutive microtiles
(55,38),(56,38),(57,38) cross the actual official COG boundary at local
x4040 in the middle tile; 76,800 m² of new bounded source content. Each
holds 321² actual aligned DTM vertices and 1,600² original 10 cm photo
pixels. Independent native source seam recheck: **28,800 photo channel samples
exact**, 321 native DTM source-file boundary posts match independent original
left/right raster interpolation exactly. All 642 shared adjacent
microtile source edge posts are byte-identical. Source-photo provider file
seam median absolute RGB8 difference is 4, versus 3 at immediately adjacent
within-file column; no invented seam blend.

Detached actual Godot 4.8/Jolt witness (tests/swiss_source_neighborhood_qa.gd)
uses the exact checked-in game's original 10 m DEM resource
(raw posts SHA verified). **8/8 pass**, original native source rendered shape
and physical shape use exact same triangle mesh, 614,400 actual triangles,
249,795 source posts unchanged, interior seam 0.0 m, outer base seam max
0.0000305 m, nine actual Jolt source/microtile seam rays maximum
0.0000788 m error and normal dot >=0.99999994, shared rendered normal
difference max 0.0000383. Outside the loaded neighborhood, base query exact.
No gameplay/launch claim, no production scene integration or GPU fps claim.

The independent SwissSourceNeighborhoodPatch bounds the witness to at most
four source microtiles, validates source manifest and each packed grid, and
feathers only exposed neighborhood edges to the established exact 10 m base.
Shared source edges remain exact, unlike feathering *every* microtile border.
This is a reusable review loader, not a live terrain streamer yet: never swap
collision geometry underneath an active contact/rolling tire. The prior 2 m
physical microtile system also aligns its physical patch boundaries to this
exact 10 m base. Before integration, implement source residency hysteresis,
prewarm ahead, stable collision handoff outside the current support manifold,
and real multi-bearing route/physics regression.

## Storage, performance and deployment roadmap

Do not load all 0.5 m and 10 cm assets at once on a laptop. The theoretical
full unique 0.5 m grid is 20,481² float32 posts ≈1.68 GB raw;
4096 independently stored grids ≈1.69 GB due shared edges.
All 10 cm RGB pixels over the 10.24 km square ≈31.46 GB raw before mips.
The two measured adjacent source pairs are 61.27 and 64.68 MB compressed
original COG bytes; extrapolating only these samples suggests ~2.4 GB DTM
and ~5.6 GB imagery for original complete source input, **estimate not
measured whole-map total**. Three actual lossless native cropped photo
PNGs are ~3.8 MB each; not a recommendation to ship every patch as PNG.
One 0.5 m microtile is 204,800 triangles; 3 loaded source microtiles add
614,400 triangles, 9 would be 1.84 million. Native hardware performance is
not established by the detached headless fixture.

1. **Base and far field** — retain exact verified 2 m national physical
   archive and existing true 40 m exterior visual source. Medium/far visual
   source LOD can use registered 2 m imagery/landcover and actual terrain
   geometry, never flatten whole landscape or repeat procedural horizons.
2. **Native near-field assets** — generate selected connected source
   neighborhoods at build time using catalog/index, canonical hashes and
   source-data manifest; keep 0.5 m native grid and 10 cm imagery-derived
   road/landcover/vegetation placement inputs. Near-ground appearance uses
   authentic source PBR scan meshes/materials, not raw stretched aerial
   canopy pixels. Real gameplay source sites belong in their own explicitly
   reviewed geographic areas.
3. **Streaming** — precompute native source packs, bounded 2–4 adjacent
   0.5 m resident support/lead tiles initially, 2 m physics elsewhere.
   Prewarm ahead based on actual velocity; exact internal edges, outer
   transition weights locked while the tire is physically supported.
   Stream source-based visual mesh LOD independently outside contact,
   spatially batch real vegetation. Bound GPU/CPU budgets empirically.
4. **Access and deployment** — no runtime download from swisstopo, no giant
   mandatory browser payload, no resurrected excluded assets. Build/cache
   verified source chunks and stage explicitly selected native packs with
   attribution; Web keeps separately tested lower-resolution fallback.
   Establish native hardware timing/visual acceptance before enabling or
   packaging broad high-res coverage.
5. **Whole map art** — official native source availability makes source-based
   replacement feasible everywhere, but does not automatically reproduce the
   reference driving game or complete art. Work by real geographic routes,
   preserve correct source ground/vegetation/rock layers, validate multiple
   actual viewpoints and physical paths per region; build volume based on
   measured artifact size/performance, not a promise of completed AAA art.

## Reproduce the bounded witness

Use system Python GDAL/NumPy/Pillow. Audit official catalog metadata without
raster downloads:

    /usr/bin/python3 godot/tools/prepare_swiss_source_coverage.py --pinned godot/assets/elevation/swiss --out /tmp/swiss-coverage

Generate three source microtiles (reuses previous downloaded original tile
from optional --known cache if provided, otherwise gets just two official tile pairs):

    /usr/bin/python3 godot/tools/build_swiss_source_neighborhood.py --catalog /tmp/swiss-coverage/swiss_source_coverage.json --cache /tmp/swiss-provider-cache --out /tmp/swiss-source-neighborhood
    /usr/bin/python3 godot/tools/verify_swiss_neighborhood_source_seams.py --cache /tmp/swiss-provider-cache --extension /tmp/swiss-source-neighborhood --out /tmp/swiss-source-neighborhood/source-seam-witness.json

The committed source catalog is canonical. A regenerated catalog is an audit:
if the provider modifies pinned-year metadata/hashes, report a difference,
do not silently substitute. The independent detached fixture should use the
canonical catalog SHA and exact raw sources.

    godot --headless --path godot --fixed-fps 120 --script tests/swiss_source_neighborhood_qa.gd -- --source-neighborhood=/tmp/swiss-source-neighborhood

The actual result was reproduced in a minimal detached project with only the
game's exact Swiss DEM resource and SwissElevation script, Godot 4.8,
Jolt Physics and the new detached loader. Logs and raw source manifest are
in benchmarks/descent/swiss-source-coverage/.
