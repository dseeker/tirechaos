# Irish and Highland full-map landscape ecology

Extend actual existing true-scale Irish1.44 × .96km and Highland2.88 × 2.24km geometry with coherent, spatially varied habitat pockets, without replacing the original roadless terrain, targets, wildlife, stones, meadow bake, landmarks or launch controls. These are authored places inspired by real landscape/ecology, not surveyed or species-accurate habitat inventories.

## References and asset provenance
- Irish NPWS [Wicklow Mountains National Park Management Plan](https://www.npws.ie/sites/default/files/publications/pdf/WMNP.pdf): open exposed upland heath/bog and grassland, wind-sculpted trees, sheltered woodland/valley vegetation.
- NatureScot [Mountain heath and montane scrub](https://www.nature.scot/landscapes-and-habitats/habitat-types/mountains-heaths-and-bogs/mountain-heath-and-montane-scrub), [Birchwood](https://www.nature.scot/landscapes-and-habitats/habitat-types/woodland-habitats/birchwood), [Mountains, heaths and bogs](https://www.nature.scot/landscapes-and-habitats/habitat-types/mountains-heaths-and-bogs): sheltered lower woodland grading into exposed upland moor, scrub and fragmented rock.
- Original existing CC0 source assets only, already licensed and documented in ASSET-SOURCES.md: [Island Tree 02](https://polyhaven.com/a/island_tree_02), [Pine Sapling Small](https://polyhaven.com/a/pine_sapling_small), [Fir Sapling Medium](https://polyhaven.com/a/fir_sapling_medium), [Boulder 01](https://polyhaven.com/a/boulder_01), [Rock Moss Set 01](https://polyhaven.com/a/rock_moss_set_01) and [Shrub 03](https://polyhaven.com/a/shrub_03). Generic low leaf/herb source is not claimed to be a literal sample of Highland heather, birch or bog species. Real photographed source texture atlases remain unchanged and rebound to each geometry-only derivative.
- Deterministic Blender4.3 geometry authoring retains complete UV foliage islands rather than partial chopped cards. Collapsible wood and stone use topology decimation. Exact full near wood surface (not the leaf/needle canopy) is the solid Jolt source. The large boulder source first welds spatially identical split seam positions at80µm while preserving per-loop UVs. Reproducible script tools/derive_upland_hlod.py.

| Source geometry | Near triangles | Far triangles |
|---|---:|---:|
| Windswept broadleaf | 9795 | 1787 |
| Juvenile pine | 1811 | 450 |
| Fir | 7416 | 1562 |
| Boulder | 2200 | 330 |
| Three moss stone variants | 1199–1200 | 219–220 |
| Two low herb variants | 450 | 144–148 |

Low plant near/far uses actual existing photographed wind/PBR shaders, no new texture or landcover edits. Actual shared authoritative landcover instance is read when regional_landcover_art is present; otherwise deterministic landscape-height/slope/patch-noise fallback. No asset license added.

## Terrain-dependent habitat authoring

Independent seeded cells produce irregular copses/woodland, lower pasture margin shrubs, exposed upper Highland dwarf pine and scattered weathered rock forms. Site eligibility considers the real slope, relative elevation, broad wet/dry habitat, original target/animal positions, actual existing rigid scenery shape footprints, old Irish scanned rock geometry, and natural catchment shoulders. Lower woodland does not colonize exposed high slopes. Branches/leaves and low soft herb/scrub islands remain visual; substantial tree trunks and weathered rocks are actual fixed terrain obstacles, not flying props. Every tree's root anchor is derived from its real near-source lowest wood vertices, including offset fir geometry; each rock samples real physical terrain triangles for exposed/buried seating. Nothing follows or fits any recorded trajectory, and no new macro body is eager within the starter crown. Stable authored IDs remain the same on unload/reload so actual gameplay solver hits count once. No walls, fences or forced progression.

Macro field uses real source HLOD MultiMesh spatial tile batches; actual near source geometry switches with actual streamed physical activation, exact collider source vertices and placement. Wood and substantial stones create local Jolt bodies only before the actual tire approaches. Live soft scrub cell batches stream and move with existing real wind shader. Planned macro footprint clearance is also incorporated into regional official meadow resource consumption, avoiding clasts/trees overwritten by turf details without rebaking compact grass.

## Actual headless grid evidence

On exact combined5acb043-derived original geometry, fallback habitat (shared landcover not yet merged on this isolated branch), **21/21** checks:
- Ireland179 macro (98 woodland,81 rocks), 934 soft plant instances planned; four downhill bands20/51/54/54, lateral sectors67/47/65, actual70-site grid, six genuine Jolt wood/stone rays across all side bearings. Peak20 live bodies/37,599 exact collision triangles; no unprotected nearby solids. Bounded9 scrub cells/54 resident herbs. Far source192,913 triangles, peak356,013 source triangles before actual camera culling.
- Highland387 macro (152 woodland,11 dwarf pine,224 rocks), 1604 planned soft plant instances; four downhill bands52/89/115/131, lateral sectors123/125/139, actual154-site grid, six genuine Jolt wood/stone rays across all side bearings. Peak22 live bodies/36,108 exact collision triangles; zero unprotected nearby solids. Bounded7 scrub cells/38 resident herbs. Far source313,967, peak442,823 source tris. None of these are GPU frame-rate guarantees; actual authored source geometry and Jolt current resident state are measured.
- Actual target IDs/parked carton counts retained in both worlds. Current headless renderer is Dummy; exact native submitted transform and actual matching body geometry are tested, not claimed native GPU readback.

    godot --headless --fixed-fps 120 --script tests/regional_upland_landscape_qa.gd -- --irish-scale --highland-scale --capture-mode --low-quality

Original natural career fixtures run separately, untouched. Optional --no-upland-ecology enables a same-source diagnostic comparison. Native art/readback remains a separate verification, not inferred from headless or generated art.
