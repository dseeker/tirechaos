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
