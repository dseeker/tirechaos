# Irish rolling meadow landscape — held opt-in

The old Ireland stage is an adapted Copernicus GLO-30 N53_00_W007_00 reference, not a geographical reconstruction. The new authored macro forms keep that exact existing asset (wicklow_reference.tres; Git blob 5418ef7afaebe4d5a14d721cd7b05d0122ea96ce). The new hills, swales, three pond sites and single brook are game-authored and explicitly **not** surveyed Irish watercourse coordinates, nor is the resampled existing reference newly acquired elevation accuracy.

Visual target references (look only; no photo or new external geometry included):
- [Dingle rolling fields, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Irish_countryside_in_the_Dingle_peninsula.jpg)
- [Sorrel Hill field forms, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Sorrel_Hill_from_Lugnagun.jpg)
- [Sally's Gap Wicklow stream, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Sallys_Gap_Wicklow_Mountains_National_Park_Stream.jpg)

## Implementation
- Independent **off by default** registry setting `irish_rolling_meadows`: use `--irish-rolling-meadows`; explicit `--no-irish-rolling-meadows` wins. Existing saved OFF retained. Only the authored Irish regional terrain can use it; mapped and other stages are unchanged. Existing world scale remains x−160..1280m, z−480..480m, with original launch and first x≤34m geometry byte-for-byte numerically unchanged. The previous starter relief remains independently selectable.
- Beyond x34m, overlapping oblique wavelengths, asymmetrical cross-field hills, gentle swales and local heaves are resolved through the same actual heightfield and existing regional mesh/collider streaming. Broad floodplain softens hill crests near the meandering brook. No new steering, velocity writes, route constraints, progression unlocks or synthetic hits.
- Three shallow sculpted pond basins and one contiguous sloping brook receive real water surface and collision-height queries. Lake materials and actual entry/drag/splash/skip path remain shared. Existing Swiss water cases use exactly old branch/material logic. Pond targets submerged by new physical basins are deterministically relocated to a clear dry bank only when necessary; IDs and counts remain.
- River shader uses real collision-bed separation per mesh vertex, a reflective panorama, animated flow and existing water impact records. No extra physics collision plane or scoring path. Existing pond native/Compatibility materials retained. Browser export performance/appearance needs actual WebGL test; native Compatibility is not browser qualification.
- Runtime preservation: no reference image asset, new data license or sound added. Parent integration should extend the pre-existing Swiss-only replay snapshot sample at `descent.gd` to `if biome==4 or world.has_irish_meadow_water()`, a non-gameplay capture-only change.

## Qualification plan
1. Exact baseline stock, positive and explicit-negative fresh processes; inspect real world flags, map bounds, seven transects and seven cross-sections; compare raw stock/negative and exact first x≤34m sample arrays.
2. Actual physics rays after streaming at eight widely separated terrain coordinates; compare physical collider identity and height to existing authoritative triangulation.
3. Three pond centers and every 8m of the brook; verify continuous descending water level, actual shallow bed, dry banks, actual distinct site IDs, no new submerged targets. Run actual natural first-run routes across seven headings and preserve prior physical gates. Do not waive strict failures.
4. Captures: actual untouched career READY, matched fixed inspection camera at launch fields, pond, brook, far rolling landscape, native Forward+ actual CPU Vulkan. Inspection views are not gameplay camera footage. Original PNGs; stock and positive same mappings and relative camera heights. Compare actual appearance to references; no photorealism/GPU-performance claim; user desktop GPU and real exported Web later.
