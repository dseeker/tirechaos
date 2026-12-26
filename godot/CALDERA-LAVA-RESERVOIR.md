# Optional topology-validated crater partial free surface

Add `--caldera-lava-reservoir` to the full earlier eroded/lava-art/refined/ropy/radiance/geometry flag chain. This is a conservative **visual** partial fill, not a physical liquid solver, not a changed collision/heating surface, and not a new hazard. Previous modes remain exactly selectable. No exterior pool is flattened or converted into a fake level lake.

## Independent authored-terrain basin audit

Actual deterministic 1m collision-grid height survey for all five existing hazard pool ellipses, with surrounding 12m margin on exterior pools and a 64m margin on crater (full rim and outer slopes). Conservative eight-neighbour priority flood from actual surrounding terrain perimeter:
- Crater: 30,621 sampled posts; 1,649 actual ellipse hazard posts, all enclosed; true authored local min748.9217409m at (36,4), full-rim sampled escape/spill798.2563477m, closed depth49.33461m. Initial truncated +12m window escape768.4187m was merely a lower bound, not the full rim spill.
- Exterior pool1: 10,101 posts (4,445 actual ellipse hazard), actual ground522.63–563.27m, zero closed depth.
- Exterior pool2: 9,047 posts (3,807 actual ellipse hazard), ground490.18–521.34m, zero closed depth.
- Exterior pool3: 10,465 posts (4,637 actual ellipse hazard), ground400.35–450.54m, zero closed depth.
- Exterior pool4: 7,979 posts (3,211 actual ellipse hazard), ground228.48–274.12m, zero closed depth.

All 68,213 posts derive from existing actual physical authored heights, not measured Kīlauea DEM. A full-to-rim-spill crater lake would hide the real tire and require changed physics; explicitly rejected. The four exterior hazards are flowing lava on steep terrain, not true reservoirs; retained as slope flows.

## Real small free-surface geometry

Only the existing enclosed crater floor near (36,4) qualifies. At stage setup the optional feature recomputes 19×19 actual physical posts locally, verifies the expected ground floor within5mm and local boundary elevation above the inferred plane, fails closed if profile changed. It clips exact physical triangular ground faces below a horizontal level of749.1217409m (only0.20m above floor), and admits only actual negative SDF connected wet terrain; a9mm shoreline margin prevents z-fighting. Actual polygon surface area18.2983m², 82 real planar triangles, inferred shallow volume1.741m³, 20 connected wet posts, local closed wall margin0.5638m, sampled actual depths0.009–0.200m, actual height depth interpolation error ≤0.054mm. Plane lies49.135m below the full-rim sampled spill. Its level is a conservative inferred artistic partial fill, not a measured lava height. Existing curved surface and raised crust remain around it and may occlude edges naturally. No terrain reshaping.

The plane has constant real world Y (no displacement or fictitious dam), restrained moving emissive skin and normal ripple. It uses the same real selected tire clearance as shallow geometry, leaving the true contact visible. No collision descendants, heat, score, drag or rest changes. True physical gameplay still uses the original exact ground beneath the plane.

**Topology QA10/10** actual authored terrain and mesh. Real playable natural/contact parity and native same-pose near/far plus actual legal basin gameplay fixtures prepared but pending shared-memory/render queue. No hardware FPS or photographic claim.

## Actual native and gameplay validation

Recovered exact source from verified bundles, fresh Godot4.8 import exit0. Uninterrupted actual playable natural QA **13/13**: 368 actual tire samples inside the validated partial planar basin, heated rolling true, direct Jolt ray still original physical terrain at 0.0124269m below visual plane at first entry. Actual target B3-EXP-00-02 hit, 102.410645m natural path, score351, duration13.35s, 487 heat ticks, 488 actual lava positions, peak/final4.058333s, 19 splashes,102 smoke, 2.008333s supported rest, same terminal position and all physical JSON fields identical to prior geometry/radiance baseline.

First actual 9-frame normalized Compatibility native comparison rejected visually: cold glossy pink/blue plane with hard edge. Material-only correction retains exact geometry and topology, blends the shoreline to previous scanned rock skin by actual visual depth, reduces sky specular reflection, warmer textured molten skin. Corrected actual 9 same-pose frames (overhead/grazing/opposite/wide and motion): changed-region grazing cool pink pixel fraction 73.18% rejected→0 corrected, warm red fraction18.68→32.03%, mean blue107.83→19.54; actual time8→14 changed92.26% of visible patch region >5 RGB levels (MAE18.02). The small warm true flat surface is visible, although shoreline is still angular/sharp and visual style still short of photoreal. The change region is a pixel-difference proxy, not a perfect semantic segmentation.

Actual corrected native legal gameplay **15/15**, same held unmodified real follow-camera position at heated RUNNING basin crossing: tire (34.79299,749.2344,5.123278), speed4.38578m/s, heat1.0s, score225, actual selected-tire clearance0.607m. Prior shallow geometry versus visible true free surface; clear physical contact underneath tire. 369 sampled basin positions (one duplicated observer sample during render-only pause), native heat/lava observer +1 over uninterrupted run, identical final physical metrics and actual Jolt depth. Exact physical parity established by uninterrupted headless run; visual capture pause does not change score, movement or real thermal integration.

All native frames actual normalized gl_compatibility/llvmpipe 640×360. No hardware FPS, fluid solver, measured lava temperature, actual photoreal or default-mode acceptance claim. Actual crater fill is only a conservative art-only 18.3m²/1.741m³ patch; exterior slope flows remain untouched.
