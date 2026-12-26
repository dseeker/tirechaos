# Regional target catalog: 102 distinct authored types

The catalog contains 102 equipment and environmental prop designs, 17 per mountain theme. These are **original component-built object meshes** reusing the game's existing documented CC0 PBR maps, not downloaded scans or palette swaps. Each physical component has a matching solid/convex collider, transform, approximate mass and material, and each object's design has a different geometry signature. The original 48 types remain.

| Region | Nine additional object designs |
|---|---|
| Irish Meadows | Watering can, empty beehive, wicker produce basket, boot scraper, garden hose reel, farm tool rack, fruit press, empty poultry feeder, fence spool |
| Highlands | Park bench, litter bin, angler bucket, canoe paddle pair, log sawbuck, birdwatching scope, portable footbridge, camp lantern, folding camp table |
| Dolomites | Bouldering crash pad, probe stand, rock hammer case, climbing helmet, portable steps, pack frame, sampling sieve, loose stone cairn, stove carrier |
| Caldera | Ash sample pail, sensor case, duct elbow, air fan, empty safety cabinet, radiator pack, inert battery cart, folding hazard sign, inert manifold |
| Swiss Alps | Snowshoe pair, goggle case, toboggan, firewood box, spare groomer track, ski service bench, piste map, inert snow cannon shell, lift sheave |
| Everest | Route flag, insulated food cache, crampons, satellite dish, portable solar panel, ice core carrier, glacier crossing ladder, windbreak, snow anchor |

Original launch stretch and wildlife seats are retained. The existing deterministic terrain eligibility and spacing rules apply to all seats. In habitats with too few existing equipment seats to cover all 17, the same sampler adds only the remaining missing types after the original 51 sites; no rows, forced routes, or replacement animals. Original crate/barrel/cairn and wildlife species do not count toward the 102.

MountainWorld equipment uses the existing finite-mass breakage solver and releases the authored component bodies after a real collision meets the design threshold. The geographic Everest field instantiates the 17 expedition recipes at eligible DEM seats with finite whole-body rigid motion; it still does not release separate components there. Approximate assembled mass accounts for hollow equipment, tubular and cloth construction rather than solid bounding volume. Design values are estimates, not measured fracture test data. Hit IDs, score/chain accounting and momentum/energy budgets remain unchanged.

## QA

Run from the Godot directory with Godot 4.8:

`godot --headless --fixed-fps 120 --script tests/regional_target_catalog_qa.gd -- --capture-mode --low-quality`

Checks cover unique geometry, positive component mass/valid physical shapes/materials, exact assembled mass, actual placements in all six MountainWorld regions and every expedition recipe at registered Everest DEM seats. Staged actual Jolt collisions use the heavy truck tire against the original milk churn and an additional farm target. No direct hit callback or generated score is injected.

This is asset/physics coverage, not an AAA visual acceptance claim. Photogrammetry or bespoke higher fidelity mesh refinement, unique foley mapping and real GPU performance/art review remain.

**Observed standalone result:** 136/136 checks passed. All six 17-type inventories appeared in actual worlds (54 seats in Ireland including three extra; 51 elsewhere). Everest registered 1,521 DEM sites, and all 17 distinct equipment bodies instantiated with exact recipe masses and matching component shapes. The 55.34 kg heavy truck tire broke the 18 kg milk churn into its six original pieces (released 17.9999996 kg; momentum residual 0.00000787 N·s; translation 145.8732 → 119.2993 J). Actual subsequent watering-can contact released its 12 pieces (2.50000006 kg vs 2.5 design; momentum residual 0; translation 1246.4232 → 1206.4355 J). Both staged physical tests use solver collision, not simulated score injection.

**Integrated radial profile verification:** 14/14 checks passed with the actual Irish, Dolomite and Caldera profiles enabled. The Irish terrain retained all 99 original layout IDs plus 49 parked cartons; Dolomite retained 93 original layout IDs plus 47 cartons; Caldera retained its 208 streamed sites plus 98 parked cartons. Each profile included all 17 region-specific designs without turning wildlife, light contact trays or parked cardboard cartons into equipment. Caldera is procedural radial rather than a legacy fixed authored site list. Magnetize's explicit ferrous seats are not silently replaced by non-ferrous recipes.

`godot --headless --fixed-fps 120 --script tests/regional_catalog_streamed_qa.gd -- --irish-scale --dolomite-radial --caldera-radial --capture-mode --low-quality`

The independent compact/world catalog regression also passed 136/136 on this integrated source.
