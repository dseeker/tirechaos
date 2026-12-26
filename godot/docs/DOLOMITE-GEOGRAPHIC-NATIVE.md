# Native geographic Dolomite: explicit opt-in

The native release continues to use the authored strata terrain by default. To try the independently verified measured Schlern/Petz route:

```
TireChaos.x86_64 -- --dolomite-geographic-native
```

Use the equivalent `-- --dolomite-geographic-native` after the executable on Windows or Apple Silicon. On a source/editor run use `--v04-world-preview --dolomite-geographic-native` to reproduce the native release's other stage presets. This is native-only, not the existing browser profile.

The named flag resolves exactly the prior eleven positive source features and suppresses the authored strata default: `--no-dolomite-strata --dolomite-survey --dolomite-survey-art --dolomite-survey-cliffs --dolomite-survey-fractures --dolomite-survey-native-ortho --dolomite-survey-whole-ortho --dolomite-survey-directional-strata --dolomite-survey-forest-density --dolomite-survey-mapped-plateau --dolomite-survey-geographic-horizon --dolomite-survey-geographic-landcover`. It includes no roof, facade craft, experimental wall material, photo-light or authored facet flags. Explicit negatives win, even against simultaneous positive flags. Parent negative `--no-dolomite-survey` or `--no-dolomite-geographic-native` restores the usual authored native profile; the latter does not disable separately supplied explicit legacy flags. Disabling art also removes its dependent mapped/forest features, disabling cliffs removes the dependent fracture flag, and disabling horizon removes its dependent landcover. Missing/invalid measured terrain restores the native authored strata (or the explicit radial/baseline fallback), including its normal materials and habitat, instead of an empty map.

Source geometry stays the exact original official 2.5m DTM (all 11,296,321 original Float32 posts verified); playable square 5.12km, fine grid 1m interpolation, 1,024 adaptive visual tiles, measured scenic exterior and geographic land cover, 55 mapped structures. Runtime logs actual resolved stage and material flags plus existing source and habitat events; no save or career rules modified.

[Actual prior complete natural career gate](https://github.com/dseeker/tirechaos/actions/runs/51973068014): nine ordinary legal launches, five physically evidenced unique hits, 8,522 points, three stars, actual supported sleeping rest each launch, 5.921km cumulative path. The earlier geographic native visual evidence is [here](https://github.com/dseeker/tirechaos/actions/runs/51972485667) (different authored versus surveyed terrain and equivalent camera roles, not pixel-aligned A/B). Full real geographic scene subsequently produced strict software Forward+ Vulkan frames, but both tested material changes were rejected; do **not** infer photorealistic acceptance, hardware performance, browser compatibility, or default readiness. The named profile exposes the independently tested geography, not a finished production art pass. Native hardware quality/performance and broader playtest gate remain distinct.

See the exact data notices under `assets/elevation/dolomite_survey*/` and `assets/elevation/dolomite_geographic_horizon/`. Source-only native implementation uses existing assets already present in native export inclusions; the exported Web payload excludes them.

## Named-profile verification

[Actual named-profile package and natural career gate](https://github.com/dseeker/tirechaos/actions/runs/51977054034) passed all 38 direct checks, actual compiled Linux release startup with default, named, explicit and negative alternatives, and actual missing-source fallback. The full independent named career repeated nine ordinary launches, 717.6s simulated, 5.921km, five physically evidenced target IDs, 8,522 points, three stars and earned mini and luxury car unlocks. Original and named paths matched to 0.1m. The 38-check direct profile witness is registered in the standard native gate; the longer natural career and package-specific witness are available for focused verification.
