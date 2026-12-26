# Mountain Avalanche kilometer-scale prototype and natural settlement

## Actual implementation

The Mountain Pass arena has one continuous 1,080 × 300 m physical terrain (324,000 m², 18.5× the previous 230×76 m Mountain arena). Approximately 72,000 triangles at 3 m spacing share rendered geometry with the real trimesh collider; arbitrary height queries barycentrically interpolate the exact physical triangles. Open lateral catchments, ridges and cross-slope variations are procedural geology, not rails, route scripts, invisible force or a real-world DEM. Distinct altitude-dependent scanned-material snow/rock/grass, 89 scattered model-matched convex-hull rock obstacles, external ravines and distance-only horizon scenery reflect the high alpine setting. Out-of-bounds terrain terminates physical actors only when they leave the actual playable extent or fall below it. The launch begins near x=-425m; the 450×250m editable field spans three independently planned demolition sections at x=0/145/290m. Existing 100-budget three target options are retained; default purchased targets are placed on plausible catchments tuned using actual previous natural rolling traces. Render-only exterior trees and rock silhouettes remain outside the playable footprint. Prior small-Mountain results are retained on their old paths; new kilometer bests use separate files. The 230m factory/urban/beach/cosmic regional geometry is unchanged except for common physical end criteria.

No elapsed-time cap: after all planned releases, actual tires, scored targets and fragments must be out of bounds or physically quiet for five seconds (linear speed ≤0.25m/s and angular ≤1rad/s, or sleeping). The former 95-second point logs motion/score telemetry rather than finishing the storm. Physics and compute remain bounded by the fixed 100/300/500 pooled tires and purchased target/fragment budget. Explicit Stop returns an honestly labeled partial result but does not update the completed-run record or personal best. Preview Stop returns to planning. Manual camera C unchanged; the kilometer chase glides laterally and longitudinally to follow genuine leading bodies after recycling, while monotonic telemetry progress remains separate. Planner section shortcuts/pan/zoom and exact terrain ray work throughout the larger field.

## Real autonomous physics tests

Godot 4.8 headless fixed-fps, no injected contact, score, position or velocity; autonomous planned natural dumps.

| Run | Actual released / section arrivals | Hits / objects | Chains / bursts | First→last actual score | Physical settle | Motion at finish | Actual score after former 95s |
|---|---|---|---|---|---|---|---|
| Mountain 100 | 100 / 55,37,18 | 25/30 | 10/3 | 47.27→111.80s | 155.62s | 0 | 7 |
| Mountain 500 | 500 / 101,60,42 | 25/30 | 8/2 | 47.27→101.90s | 193.17s | 0 | 9 |
| Beach 100 | 100 / 65,35,29 | 20/27 | 6/1 | 10.72→44.71s | 174.00s | 0 | 0 |
| Cosmic 100 | 100 / 98,75,64 | 27/30 | 6/3 | 12.28→55.12s | 99.09s | 0 | 0 |

Mountain 100 final 19/19 checks; 500 final 18/18 checks. Six arbitrary triangle height points matched within 3cm and all 89 physical rocks had convex model hulls. Max individual tire x=518.06m from nominal launch -425 (>943 horizontal metres travelled). 100 actual lead samples framed 1,438/1,526 (94.2%); 500 framed 1,768/1,901 (93.0%). Script-only average 0.64ms/2.39ms per tick (excludes solver/GPU); wall time in fixed-fps headless mode 29.92/85.77s, not displayed FPS. Manual Stop fixture checked persistent run count unchanged. Actual planner camera ray hit site x310.5m, z0, then placed, budgeted, saved, restored and panned. Beach and Cosmic actual audits before executor reset (11/11 assertions each) showed four moving bodies and zero new scores after 95s for Beach, zero movers at 95s for Cosmic; actual remaining bodies were allowed to settle rather than forced freeze at a clock value. Unlike these two particular runs, the new Mountain's real post-95 scoring proves why the old general cap is unsuitable for the expanded prototype.

This remains an independent art/scale prototype, not a released feature. Not actual GPU performance or a proof of AAA photorealism. Later industrial/urban 500m revisions, more purchasable regional models (separate catalog work), real world-specific terrain assets and user playtesting are outstanding.

Reproduce:
- `XDG_DATA_HOME=/tmp/storm-km-qa godot --headless --path . --script tests/avalanche_kilometer_qa.gd --fixed-fps 120`
- For capacity add `-- --storm-count=500`; for old cap audits `-- --storm-map=3` or `-- --storm-map=4`.
- Planning test: `tests/avalanche_kilometer_planning_qa.gd`.
- Real native capture fixture: `tests/avalanche_kilometer_views.gd -- --capture-dir=... `. It captures actual planner and autonomously simulated 100-tire game frames, never injects contacts/score. Compatibility software frames must be labeled as such.
