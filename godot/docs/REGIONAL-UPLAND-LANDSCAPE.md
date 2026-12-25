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

## Natural clean career and native combined evidence

Actual original unmodified fallback-career fixture Irish16/16, clean: 0° 1001.499m/187.767s/1188 score/2 hits not passed; -8° 946.097m/170.242s/2210 cumulative/4 unique actual hits, 3 stars, unlocked adult bicycle + wheelbarrow. True supported sleeping, zero linear/rim speeds on both. Actual ecology stream peak16 live solids/28,799 exact physics triangles, peak11 soft cells/68 herbs, zero missed nearby, actual natural max update12.518ms software host, 74 body activations across both shots. Actual Highland original full17/17: 0°2047.731m/260.242s/646 score/0 hits, correctly not passed; -5°1775.140m/217.700s/1734 cumulative/5 actual distinct hits, below1750 so correctly not passed; +5°222.924m/29.175s/2390 cumulative/7 unique hits, 2 stars, unlocked motorcycle. All naturally settled with zero linear/rim speed; no force, position or score injection.

Combined trial branch8ff15c7 added shared landcover: actual grid21/21, native matched old/new material capture six upper/mid/lower views on both mountains, both native12/12 real MultiMesh getter and matching scaled source Jolt transform/ray checks, max0m error. The new surface removes conspicuous old squares/neon but existing sky horizon smear and sparse canopy still prevent photorealistic acceptance.

The first foliage material binding incorrectly reused the raw BLEND glTF material (Godot mode4 alpha depth prepass), bypassing the game's existing opaque source island and padded CC0 leaf atlas treatment. Correction reuses the established source correction in MountainWorld, explicitly opaque where the leaf/needle geometry defines its silhouette, original padded broadleaf color/normal/ORM maps, and leaves original pine MASK cards intact. Old/corrected actual material tests7/7 both, identical Irish179-site layout digest cbdcaaedff5c8183783de22d5c8207dcc3ed81899bad62f06860f314d3b5b359, same source geometry. Actual combined material-only native ec752aa six corresponding views12/12, same cameras and primitive counts, source renderer settings restored; leaf colors improve, but actual canopy remains too sparse. A separate richer complete-island visual geometry refinement is needed, not a claim of final art quality. Raw original native proof and full natural session traces separately archived; selected actual output logs are in this repository.

## Mature canopy source pilot

Richer complete source foliage-only UV islands use the unchanged original solid wood arrays and bounds; no change to physical layouts or IDs. Near/mid/ultimate source tris: broadleaf 21,996/4,444/1,787; pine 4,310/1,310/450; fir 18,216/4,453/1,562. Ultra retains exact old low HLOD; mid follows camera/tire within 220m Web or380m desktop; actual physical near remains original activation policy. Actual 21/21 canopy QA exact entire original wood arrays; matched six native frames12/12 real source pose/Jolt ray, unchanged cameras. Foliage silhouette improved but the prior stage visual looked sparse, not a final photoreal result.

Add authentic mature [Silver Birch](https://tevy.dev/models/silver-birch) and [Scots Pine](https://tevy.dev/models/scots-pine), Tevy v1 CC0, exact official LOD1/2 / texture decode source hashes under `assets/models/upland_mature/*/SOURCES.json`. Actual imported complete node local transforms baked into shared local mesh; source alpha-cutout retained with mipmap coverage, no source texture replacement. Actual dimensions 18.04m birch, 21.02m Scots pine; 11,108/5,446 and 11,450/1,942 source LOD triangles, actual solid trunk 694 and 864 tris respectively, no canopy collision. Lower shelter groves use deterministic independent habitat cells and exact original plans/soft plants/target clearance. Existing 179/387 macro and 934/1604 soft plan records preserved on fallback; 47/69 adult trees added, 226/456 total macro. Actual mature geometry QA9/9, six Jolt source trunk rays. Full regional grid QA21/21, zero guard misses, peak32/29 active solid bodies and 43,315/36,108 exact collision triangles; 900,159/789,026 peak source visual primitive triangles before culling. New mature woodland is separately bypassable for diagnostic comparison with `--no-mature-upland-woodland`. No GPU FPS claim. Actual native and gameplay regression remain distinct checks.

### Combined source and actual natural gate

Exact combined test tree e74d748afed97beafebfdb23d2a9e9166ef32f3f (accepted root744ed6c plus mature incremental dcf3dd8, shared authoritative landcover and corrected regional horizon flags), mature source QA9/9. Irish179 original macro +47 mature birch,934 original soft instances; Highland380 original macro +76 mature pine,1,591 original soft instances. Actual mipmapped source atlas alpha and normals, entire existing physical layout digest unchanged and six actual source trunk ray contacts. Four matched native actual before/after views 8/8 checks, true MultiMesh getter and matching scaled source Jolt transform max0m; screenshots preserve same actual cameras, terrain, old ecology and scene. Renderer gl_compatibility software Mesa, explicit native Web light-unit/TAA profile restored before final gameplay; *not* a discrete GPU frame-rate or AAA-quality claim. Near genuine tree silhouettes improve, low-budget Web shadow policy and full-map ground/atmosphere/art quality need further work. Actual camera frames and original scripts separately archived. Native visible source draw calls/primitives:
- Irish opposite bearings134→158/235,818→350,616 and151→195/227,386→435,846.
- Highland opposite bearings214→231/243,727→301,179 and238→260/329,172→431,088.

Both original untouched actual natural career fixtures passed:
- Ireland16/16, legal 0° 1001.499m/187.767s/1188 score/2 hits no pass, -8° 857.027m/153.225s/2151 cumulative/6 distinct hits, earned3 stars + adult bicycle and wheelbarrow.
- Highland20/20, legal 0°2024.003m/291.808s/844 score/1 hit, -5°2055.469m/248.967s/1538 cumulative/2 hits, +5°2073.645m/290.475s/2044 cumulative/2 hits correctly not passed, -12°107.680m/16.842s/2445 cumulative/4 real distinct hit IDs, earned2 stars + motorcycle.
- Actual all six runs ended naturally in supported rest/sleep with zero linear and rim speed. The new independently selected macro sites alter natural route outcomes, not stage goals/score rules. No manual force, target, score or pose injection; actual normal player launches.
- Logs under `benchmarks/descent/upland-mature/`, actual source and native evidence records separately retained.

    godot --headless --fixed-fps 120 --script tests/irish_regional_career_qa.gd -- --irish-scale --highland-scale --capture-mode --low-quality --regional-landcover-art --regional-horizon-art
    godot --headless --fixed-fps 120 --script tests/regional_career_clearance_qa.gd -- --irish-scale --highland-scale --capture-mode --low-quality --regional-landcover-art --regional-horizon-art
    godot --headless --script tests/regional_upland_mature_qa.gd -- --irish-scale --highland-scale --capture-mode --low-quality --regional-landcover-art --regional-horizon-art

Final exact combined full spatial grid21/21: Irish70 sites, Highland154 sites, six actual matching Jolt wood/rock rays per stage,0 guard misses, peak32 active per stage,43,315 /37,488 actual solid triangles, source visual peak900,159 /796,109 before culling. Actual target and parked body count retained through full sweeps, streamed back to summit. Original and combined actual logs tracked as text files.
