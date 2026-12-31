# Irish Meadows: visual and first-run review (2026-12-31)

This is the working acceptance checklist for the desktop-first Ireland overhaul.
The runtime currently under qualification is `ec654aaa6ca037b5bd54cef90fb0330c619c4961`.
This record is not a release approval. The existing public version remains available.

## Experience we want

A small bicycle tire should deliver an exciting first impression in a beautiful,
living Irish meadow. The map is a broad landscape with asymmetric ridges, short
uphill/downhill sections, meadow pockets, hedged fields, shallow ponds and a
winding brook. The player's throw changes the physical route. No automatic
steering, scripted collisions, fabricated scoring or distance-only finish.

The default Skate camera should feel like a low handheld action camera:
a fixed physical eye height across tires, damped anticipation and follow,
terrain clearance, whole-tire framing, visible ground and horizon. Giant tires
should feel huge rather than having their apparent size normalized.

## Current evidence and remaining work

| Area | Evidence on held source | Next acceptance |
|---|---|---|
| First ten seconds | Default real child tire made two contacts; first at 0.81 s; default and left runs made two each, right one; all three still moving at 10 s. | Seven legal headings, 3 long routes and unchanged disabled fallback; genuine impacts and natural acceleration/heading changes, no early route walls. [Run 53011283951](https://github.com/dseeker/tirechaos/actions/runs/53011283951). |
| Whole-map shape | Near and far field relief authoring tested against the physical surface, with real alternate routes. Original far route definition falsely classified a real looping route as stationary; retain the historical red. | Corrected actual route-only qualification with real excursion and path, review rolling terrain at opening, both flanks, middle and lower valley. [Run 53011780891](https://github.com/dseeker/tirechaos/actions/runs/53011780891). |
| Water | Four genuine positive crossing sites, source-driven traveling normals and splashes. Pool/riffle candidate has 339 continuously wet center samples and real varying width. | Actual native crossings, pool and riffle mesh depths, no new submerged scored target or false water; darker wet substrate, continuous vegetated banks and natural reflections. [Pool run 53012385123](https://github.com/dseeker/tirechaos/actions/runs/53012385123), [wetbed run 53012406694](https://github.com/dseeker/tirechaos/actions/runs/53012406694). |
| Turf and habitat | Actual native vegetation source and whole-map roots exist, but real reference comparisons still show sparse tree lines, discrete grass tufts and bare banks. The OpenGrass prototype has real contact-driven flattening, no wet leaks in sampled locations, and no new collision bodies. | Replace only overlapping old grass/turf, preserve flowers and ferns. Actual raster quality and pop-free transitions, contiguous irregular field hedges, mature woodland corridors and thick reed/sedge margins; every visible mature solid obstacle has actual collision. [Broad habitat run 53009902998](https://github.com/dseeker/tirechaos/actions/runs/53009902998). |
| Wildlife | Original animals remain; independent geographic pockets use existing actual licensed rigs and bodies. | Actual safe dry trajectories, complete gait/collider/gap proof, original identities untouched, both flanks and near/mid/far pockets. Review animal, bird and butterfly density/animation in actual screenshots. |
| Lighting | Original licensed HDR source imported into real Web path. Its initial flat cobalt horizon was visually rejected. | Correct actual photographic near-horizon row and azimuth variation rather than applying a screen tint. Natural grass and shadow contrast, no cyan band; preserve previous neutral/cloudy option. |
| Camera | Actual safety checks show zero terrain/ground framing faults on tested native routes; fixed-eye capture makes tire larger and visually distinct. Strict h−10 source-manifold estimate comparison and Swiss enclosing-sphere scale are still red. | Common physical operator distance candidate, no site fitting; retain exact failed evidence. Review genuine full phase hit, camera stability, tire/ground, near-bypass and scale across all tires. [Camera run 53009088851](https://github.com/dseeker/tirechaos/actions/runs/53009088851). |
| Whole experience | Integrated held source has individually reversible features, explicit OFF wins. | [48 matched actual native landscape views](https://github.com/dseeker/tirechaos/actions/runs/53012288304), natural default gameplay impact screenshots, rerun physical + Web/native release checks after final source integration. |

## Real photo reference board

The target is not a literal surveyed replica of these photos. Compare the
meadow turf, irregular hedges, woodland framing and naturally dark water:

- [County Sligo: Anne Burgess, Grassy Fields (CC BY-SA 2.0)](https://commons.wikimedia.org/wiki/File:Grassy_Fields_-_geograph.org.uk_-_8391253.jpg)
- [Dingle Peninsula: Einaz80 (CC BY-SA 4.0)](https://commons.wikimedia.org/wiki/File:Irish_countryside_in_the_Dingle_peninsula.jpg)
- [Killarney: Humphrey Bolton, Deenagh River (CC BY-SA 2.0)](https://commons.wikimedia.org/wiki/File:Irises_on_the_banks_of_Deenagh_River,_Killarney_-_geograph.org.uk_-_5944033.jpg)

Actual Godot software Vulkan screenshots are technical evidence, not proof of
physical GPU performance or AAA quality. For each new candidate capture actual
READY, running Skate, a genuine impact with the cinematic orbit and return,
upper/middle/lower meadow, both flanks, water close-up and wide field. Compare
same legal positions and camera poses where geometry permits; label diagnostics
separately from natural gameplay, and do not stage fake impacts.

## Release workflow

Do not promote the preceding technically qualified release simply to bypass
the Ireland experience review. Run independent native and Web qualification on
the final immutable source; keep stable saved preferences and existing modes.
Then verify desktop packages and GitHub Pages, capture fresh version-matched
actual gameplay from mid-run spectacular but genuine scenarios, and re-edit the
showcase with multiple actual Skate/drone/orbit lenses, visible effects and
clear version labeling. Never relabel older gameplay footage. Native
Windows hardware review remains distinct from hosted software Vulkan.

## Qualification update: physical time and source art

The full held composite [run 53011283951](https://github.com/dseeker/tirechaos/actions/runs/53011283951) retained the strict red result: default one scored impact and a 7.38-degree turn below the 8-degree acceptance target. The remaining positive route and long-run criteria were met, and stock/explicit-negative controls matched. Investigate the causal difference instead of placing new objects on a measured trajectory: exact local and hosted first-contact position, velocity and impulse matched, but the wall-clock cinematic phase set different simulation time scales immediately afterward. A separate reversible physics-tick-owned cinematic envelope is the next gameplay gate. Keep the actual rendered orbit and transition, manual/reduced-motion/pause behavior, scores and existing fallback. Test multiple renderer frame cadences with real solver receipts; do not lower existing acceptance thresholds.

The corrected far geometry route test [53011780891](https://github.com/dseeker/tirechaos/actions/runs/53011780891) passed all 20 real routes. The prior red misclassified a real looping route by terminal displacement; the corrected witness uses actual path/excursion, retains the original result, and rejects stationary/teleport controls. Visual acceptance is still separate. The geographic central tract requires actual Irish bare-earth terrain detail; high-resolution official source acquisition is being screened for complete, licensed coverage without filling missing elevation samples. Any blend of complete source field patches is an authored composite, not a surveyed replica.

Local actual wildlife placement passed 199 checks: 32 added licensed physical actors across all 16 prepared grazing pockets and six species; 5,120 real sampled gait states, zero wet samples or collision overlaps. All original 192 target identities remained. Native actual photos and independent full gameplay/fallback qualification remain open.

Actual vegetation comparisons still show repetitive tufts, bare riverbank and isolated tree silhouettes. The licensed OpenGrass experiment must replace only overlapping short turf, keep flowers and ferns and real solver-driven flattening, and use the exact physical surface. Add physically authoritative mature woodland corridors and contiguous hedges at READY, with no visibility-dependent collision registration. The broad native software-rendered solver capture timed out; do not present its incomplete recording as qualified. Favor headless full trajectory evidence plus selected actual native event windows, preserving all production render settings.

The corrected optional afternoon HDR removed a cobalt horizon band in actual exported Web, but another stretched source-row artifact remains. Prefer the original cloudy Ireland art unless the optional new exposure and horizon treatment pass real matched editorial review. The optional wetbed captured true exported Web water entry/exit and exact source PBR imports, but a stock solver control differed from the positive and explicit-negative runs; preserve that red while checking actual prelaunch physics-server transforms and control history. Pack-size limits and visual source quality stay unchanged.
