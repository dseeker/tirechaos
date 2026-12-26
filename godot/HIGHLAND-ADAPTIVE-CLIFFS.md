# Highland Run — measured adaptive cliff visual pilot

Native-only explicit `--highland-observed-cliff-lod` atop the already verified observed habitat pilot. Original Scottish Public Sector LiDAR Phase I original exact 8,886,361 Float32 1m posts, source physical sampling, tire/target colliders, gameplay, scoring and real legal terminal remain unchanged. No procedural heights, no artificially inserted rock walls, no claimed geographic overhang reconstruction. Default/Web unchanged.

The former playable visual coarse mesh used 8m across 196 tiles (156,800 triangles), despite retaining actual 1m physical terrain near the tire. 95 tiles had >1m P95 true-source visual sampling error; 30 exceeded 3m. The pinned source-derived plan selects actual 2/4/8m visual sampling from measured slope and triangle-vs-true-source error (local relief/curvature). Coverage is **all 196 playable tiles**: 58×2m, 55×4m, 83×8m, 984,800 base triangles. Worst tile P95 source error 7.965988m→1.351165m. The entire measured nonphysical apron uses exact original source at 8m rather than 12m, with original OS50/actual halo outer source unchanged. No finer-than-source claims.

Plan SHA256 `465dbfd93b877e24ce5181926db397958e715b799f5b5f81c3e103854a9a2daa` and original source SHA `42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c`. Reproducible from original licensed source:
```
python3 godot/tools/prepare_highland_adaptive_cliff_lod.py --project godot --out godot/assets/elevation/highland_observed_cliff_lod.json
```

Existing exact visual-only seam connectors close actual varying-sampled linear edges only; physical 1m HeightMapShapes unchanged. Actual local Godot 4.8 source QA 7/7: direct original source sampled-mesh posts max error0.00003052m, 147 differing static edge connectors (19,496 actual two-sided triangles), raw preclosure maximum gap12.60788m, actual seam vertex deviation0.00011342m and area deviation0.001504m². Sample actual CPU mesh builds ~30.1ms 2m (12,800 triangles),9.37ms 4m (3,200),2.37ms 8m (800); these are measured local CPU, not hardware GPU acceptance. Actual existing native headless legal run remains exact 8424 frames, path642.651789m, drop274.930908m, score3133, real B1-SITE-15 contact1.808567Ns at8.735974m/s.

Actual native shadow caster review keeps original fine terrain shadows. Only mapped 2/4m error-sensitive coarse tiles within actual live directional shadow distance (camera/AABB distance), with actual camera visibility or potential sun-upstream casting, may cast; range hysteresis20m, ≤12 coarse tiles and update0.25s. No blanket entire-map/apron cast shadow enable and no distant camera shadow range inflation. Exact native scene base triangle counts, CPU build and actual draw calls/primitives collected from real Forward+ software renderer separately; no GPU frame-rate claim.

Review two actual separately labeled frames: original legal user launch moving wheelbarrow (same gameplay camera/motion), and a deliberate render-only measured cliff inspection camera near actual source q=(340,-380) +45m overlooking true steep source tile (8,8), tire/score paused unchanged, no injected contact or movement. Both arms share same observed class/material/grass/HDR art and exact physical source. This is a technical source progression, not photoreal release acceptance.

