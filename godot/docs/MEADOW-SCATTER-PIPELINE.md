# ProtonScatter editor-to-runtime meadow pilot

Development branch only. The existing game uses real scanned vegetation, rocks and broadleaf tree copses with licensed CC0 PBR maps. This pass improves **placement and runtime batching/streaming**, not the source geometry of the scans or the physical terrain.

## Actual integration

The official [ProtonScatter](https://github.com/HungryProton/scatter) editor plugin (MIT license; upstream commit `7198cc00078ebde61307578137c3f35223c6e438`) is enabled in the project alongside the original **Tire Chaos Meadow Bake** EditorPlugin. Vendored editor source, icons, masks and presets are not shipped in game exports. No third-party demo assets/models are included. [Spatial Gardener](https://github.com/dreadpon/godot_spatial_gardener) was reviewed as a painting/octree alternative but not added: a second overlapping scatter editor is unnecessary.

In Godot editor, use **Project > Tools > Bake Irish meadow: Web / Desktop low / Desktop high**. The editor tool starts the actual game initialization in an isolated headless process, then runs the upstream modifier stack from the editable `assets/irish_surface/meadow_scatter_recipe.tres`. A separate per-12m-cell seed drives official Random Inside and Randomize Transforms, generating actual world XY positions, yaw and uniform scale. The authoring tool reads the actual upstream transform list and applies the game's own habitat rules: true physical triangle height, slope, existing soil exposure, cell-edge minimum spacing, clearance for actual wildlife and scenery. Low plants retain actual source size. The result is compact native `.res` data with deterministic cells and geometry/clearance fingerprints, so replay or player progress is not changed.

Runtime automatically uses a compatible baked profile in next-generation Ireland. The resource is game-native and has **no runtime ProtonScatter dependency**. It streams spatial MultiMesh batches near the live camera/tire and changes to real importer-generated lower-detail meshes per cell with hysteresis. It does not create grass colliders, move or remove targets or change scores. Missing/stale data, other maps, and the explicit `--scatter-live` switch retain the existing runtime vegetation path. Other terrain implementations may require their own habitat and geometry signatures. This is a finite region pilot, not a fully async multi-kilometer world streamer.

The current authored rock/tree collision system remains independent: opt-in real scenery uses matched source geometry and Jolt collision. ProtonScatter's direct PhysicsServer collider option is available in the editor for cosmetic assets but deliberately not used to replace gameplay-controlled collision identity. An actual staged Jolt ray fixture exercises an opt-in scanned rock collider while confirming no grass physics and unchanged existing bodies.

## Reproducible CLI

```sh
godot --path godot --headless --editor --import --quit
godot --path godot --headless --script tools/bake_meadow_scatter.gd -- --profile=web --out=res://assets/irish_surface/meadow_bake_web.res --capture-mode --low-quality --scatter-live
godot --path godot --headless --script tests/meadow_scatter_bake_qa.gd -- --capture-mode --low-quality --scatter-live
```

The `low` and `high` profiles output their own resource. Native exports include the baked profiles. Web exports only the web profile; editor addons and authoring recipe are excluded from all exports.

## Verification to date

Standalone upstream plugin fixture on Godot 4.8 uses an actual existing CC0 source grass variant and an inclined Jolt collider (not a demo scene). It generated 240 actual instances in 4 MultiMesh batches; repeated build gave identical SHA-256 `0244c362ccfc4dcc42ce857b2badd8b37901c8b3a839ef66b84a425948a5d676` of point origins, max physical projection error 0.00000086 m. This confirms real upstream positions, projection and instancing rather than inferring compatibility from a README.

The integrated actual career world test passed 13/13 checks: 664 selected placements in 24 cells, independent overlapping-cell reproduction, deterministic digest, exact packed resource round-trip, physical triangle grounding, habitat clearance, true live native MultiMesh/HLOD switching (322 active instances, 23,894 submitted triangles, 49 surface batches at the alternate reference, 93 mesh switches on the final Web vegetation mix), all original scored targets and physical scenery retained, explicit visible scanned rock collision confirmed by Jolt ray.

## Final baked profiles and actual runtime

| Profile | Fixed data cells | Authored placements | SHA-256 transform digest |
|---|---:|---:|---|
| Web | 104 | 2,591 | `431ee564bedc68df42909487fde90689b89c40ad0d11cb24bff1382b13243326` |
| Desktop low | 104 | 4,642 | `26237a50840487c80f3786d2647fd64f988f1e80ce7b9d873752b65dad9a671e` |
| Desktop high | 104 | 109,553 | `d4e68e2677d58b7fbf2c29aa28139069c66dfeba2d70dbf1221a4764e9b21e23` |

Web uses approximately 53KB resource, low 93KB, high 2.1MB. The independent Web refinement increases real taller grass source proportions in fertile pockets without inflating the authored position count, keeping the same genuine source textures and metre scale.

Actual clean career startup tests: low5/5, high5/5, original-path override2/2; each fresh natural Space launch physically broke the real starter tray and scored315 without injected positions or score. Low profile actually loaded 4,642 authored, 1,993 resident, 195 live cell-variant nodes vs original 4,124 eager placements/482 nodes. Low single cold scene setup 12.9s vs original13.0s; these are single software host runs, not a statistically valid performance benchmark. High loaded109,553 authored/47,532 resident with 2.82m resident submitted source triangles and 289 cell-variant nodes. Both preserved the same 62 scored target sites and 108 physical scenery bodies.

An actual Godot Web preset PCK export completed and was mounted in an independent scratch project. The packed file includes the Web native data resource, does not include low/high desktop data, ProtonScatter editor code or the editor recipe. No full Web wasm/browser FPS validation is claimed. Native game fallback does not require the addon at all.

## Actual matched native A/B

Godot 4.8 Compatibility, Mesa llvmpipe, 960×540, project Web non-photometric/TAA-off settings. Same actual game scene, camera transform, tire/actors/terrain/lighting; freeze scene clock and identical wind parameters, only switch vegetation node. The close camera deliberately looks at a real selected taller grass patch, both versions use the identical pose and hidden HUD. Actual source images and logs: [benchmark folder](../benchmarks/descent/meadow-scatter-pilot/). At actual ready view, 1,907 legacy authored instances/299 nodes vs 2,591 baked authored but 535 resident/94 nodes. Full visible draw calls 492 → 502; primitives 376,269 → 383,931 (about 2% more rendered geometry). Close ground camera: 241 → 249 draws and 195,564 → 200,089 primitives. Actual taller grass and sparse herbs remain visible; the landscape and actors are unchanged. The visual difference is modest on this sparse Web profile; this is a placement/streaming improvement and source workflow, not an AAA-art transformation by itself. Desktop high scene/profiler and true browser performance remain to verify.

The current authored data uses the compact legacy Irish height mesh. When the separate true-scale geometry or terrain relief landcover mask is integrated, rebake using that terrain's physical triangle height sampler and updated habitat recipe; never silently load mismatched data. The fingerprint and original runtime fallback are the safety boundary for this pilot.

## 1.44 × .96 km radial Irish integration

The same official editor author now generates **sixteen native point-layout templates per density class** for the regional profile, rather than writing millions of eagerly placed instances. Each of the 9,680 intersecting 12m cells deterministically chooses one official template and applies a cell-specific quarter-turn/mirror. The actual regional physical 1m or 2m triangle heights and slope are evaluated from a local sampled grid and the real stage clearance grid; no stale compact positions, physics changes or route blockers. Broad high-density grass uses moderate (20 × 20 candidate class) and the original dense 185 × 104m launch habitat uses the high (38 × 38 class). World-space soil/habitat and target/collision clearance determine real accepted placements. Each regional resource stores valid fingerprints for both the exact standard and dense noise-geometry profiles. A different terrain profile or fingerprint triggers the original regional art fallback.

| Resource | Stored official template points | Covered grid cells | File size |
|---|---:|---:|---:|
| Regional Web | 672 | 9,680 | 11 KiB |
| Regional low | 1,200 | 9,680 | 19 KiB |
| Regional high | 34,432 | 9,680 | 500 KiB |

Template counts are **not** a count of physical or eagerly allocated world plants. Live cells are instantiated only near the real camera, old cell meshes/data are removed before new ones, and runtime updates build at most six new cells per refresh near-to-far. HLOD changes only the visual source mesh, preserving actual placements. Decoupled source data is deterministic and stays bounded while players cross all catchments; the current radial world is finite. To rebake use the new regional editor menu or pass `--irish-scale` to the CLI and `--out=res://assets/irish_surface/meadow_bake_regional_web.res` (or low/high as appropriate).

**Integrated verification (catalog expansion included):** low, 2m terrain 18/18; high, dense 1m terrain 18/18. All three distant catchments received deterministic real placements matching actual Jolt triangle collision, and natural default launch hit the real starter tray (score314). Low peak69 live cells/3,487 resident instances/max per-cell generation 4.788ms; high peak69/55,998/max22.738ms, with 3.21m resident source triangles at ready. These are software host measurements, not GPU frame-rate guarantees. Both retained actual99 target sites,49 parked cartons and99 physical scenery bodies. The updated compact default runtime passed5/5, score315; 1,993 resident of4,642 authored, unchanged transform digest and updated clearance fingerprint. An actual Web export pack mounted successfully: both compact and regional Web native resources present, all four desktop data files, recipe and addon absent. This proves export packaging, not full browser execution or performance. Logs and actual trace: [regional benchmarks](../benchmarks/descent/meadow-scatter-regional/).
