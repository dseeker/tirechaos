# Experimental features

Open **Settings → Experimental Features** from the main menu, pause menu, or F12 on desktop. Browser players use the visible Settings button. These are individually reversible, actual optional engine or rendering paths, not promises of unimplemented plugins. The normal audio, quality, film and comfort settings remain independent.

Changing a switch writes only the existing `user://tirechaos-settings.cfg` **experimental** section. It never replaces earned career data, current tire physics, or mode records. On Web, a versioned origin-local journal of only the boolean experimental preferences protects rapid reloads from asynchronous IndexedDB synchronization; the canonical ConfigFile is reconciled on startup. No career or ordinary volume data is mirrored. The next **application restart** (browser: reload the tab) applies the new preferences. The settings page distinguishes saved preferences, the current startup-latched effective request, the next startup request, and pending restart. For dependent material fragments, disabling textured surface effects retains the saved choice but temporarily disables the control and the effective fragments request; enabling the prerequisite restores the choice at the next startup. Reset Experiments restores only the opt-in backend defaults. Unsupported renderer, missing extension/resources, or unavailable browser storage is shown and the control is disabled. A backend can still choose its existing safe fallback after source validation; a requested switch is not a claim that the optional backend successfully loaded.

| Switch | Default | Actual runtime path | Availability / fallback |
| --- | --- | --- | --- |
| Baked meadow scatter | On when data exists | Existing Proton Scatter-derived bake / live layout | Native and browser, live layout if unavailable |
| Summit Avalanche | Off | Existing Mountain Storm summit terrain and separate record namespace | Native and browser |
| Terrain3D • Swiss Alps | Off | Official pinned native GPU clipmap, visual-only away from tire | Temporarily held pending proven native rendered stability; authoritative surveyed mesh fallback |
| Terrain3D • Caldera | Off | Official pinned native GPU clipmap, authored radial/eroded profiles | Temporarily held pending proven native rendered stability; authoritative terrain and lava remain |
| Voxel Tools | On when addon exists | Actual native Transvoxel editable outcrop geometry/colliders | Native only; exact baked states otherwise |
| Photogrammetry | Off | Representative real source scans and measured hulls at existing targets | Native source data only |
| Everest survey relief | Off | Actual 30 m DEM visual posts and derived surface material | Native source asset; existing physical DEM unchanged |
| Surveyed cinema lighting | Off | Existing native Swiss/Everest physically calibrated environment | Forward+ physical units |
| Standalone daylight | Off | Existing Trials/Creator photographed HDR source-sun alignment | Forward+ physical units |
| Irish/Highland contact-grade lighting | Off | Existing native local indirect-fill/SSAO experiment | Forward+ physical units |
| Textured surface and contact effects | Off | Source-alpha atlas for rolling/impact particles and material-aware contact effects | Native and Web; explicit legacy impact diagnostics retained |
| Material-specific impact fragments | Off | Irregular solid textured fragments plus fine contact particles | Native and Web; requires textured surface effects. Existing legacy-decorative opt-out wins. |
| Stable regional vegetation stream | Off | Tire-seat prefetch and near-root retention on supported regional ground ecology | Native and Web; no change to physical terrain or scoring |
| Cinematic HUD refinement | Off | Actual compact contrast-refined HUD and launch controls, not simulated telemetry | Native and Web; reduced-motion remains authoritative; explicit legacy URL review stays locked |
| Source-textured cardboard | Off | Actual sourced albedo, normal and roughness on existing lightweight carton panels | Native and Web; original geometry, mass and collision remain |

Explicit negatives override positives, saved choices and Web HUD review query. The text reports effective **requests**, not a guarantee of successful backend instantiation in every scene. The original source-asset and runtime fallback checks still determine the actual backend.

## Existing engine and add-on inventory

- Godot **4.8**, built-in Forward+ native renderer and WebGL Compatibility exporter. Jolt is the existing core 120 Hz physics engine, not a cosmetic or unsafe runtime switch.
- [Terrain3D](https://github.com/TokisanGames/Terrain3D) **v1.1.0-stable**, MIT, pinned official archive SHA-256 `51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243`. Existing native bridges instantiate Terrain3D through ClassDB and import actual authored/surveyed datasets. Plugin collision is disabled; the local mesh/collision remains authoritative. Browser intentionally omits the extension. **Both desktop user switches are temporarily held**: actual official Terrain3D first-draw software Vulkan crashes are under separate investigation. Native headless mesh/physics validation does not establish GPU draw stability; hardware stability is unverified. Existing explicit diagnostic CLI remains available and does not change ordinary safe defaults.
- [Voxel Tools](https://github.com/Zylann/godot_voxel) **v1.7x**, MIT, pinned official archive SHA-256 `600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8`. Native runtime can edit actual voxel mesh states and matching colliders. Browser fallback uses pre-baked corresponding states generated by the same native mesher.
- [Proton Scatter](https://github.com/HungryProton/scatter) **4.2.0**, existing editor workflow, plus Tire Chaos Meadow Bake **0.1**. The player runs deterministic baked cells or live placement, not the editor plug-in as an arbitrary runtime renderer. The switch is accurately labeled as the bake, not the add-on itself.

## Adding the next optional backend

1. Add a typed `ExperimentalFeatures.Definition` with stable key, user-facing title/detail, safe previous default, explicit positive/negative CLI aliases, actual platform capability and real resource requirements. Do not register an unavailable, unconnected placeholder.
2. Replace only the existing runtime request predicate with `ExperimentalFeatures.runtime_requested(&"stable_key")`. This startup-latched constant-time read preserves ongoing physics and supports hot-path callers. Each backend still validates its own actual source and falls back safely; never substitute an unrelated feature to satisfy telemetry. Existing CLI explicit flags and capture/baseline QA win over saved preferences.
3. Keep the menu description tied to actual functionality and scope. No third-party install occurs from the runtime settings screen. Native optional extension installation remains the pinned build/development workflow.
4. Exercise the actual public Settings controls, save/reset with old settings intact, application restart, real loaded backend evidence and exported browser fallback. Compare actual screenshots where visual claims are made. Keep new features safe-off until verified; existing safe-on backends preserve their prior defaults.

### Irish true-scale source pasture (held, default OFF)
`--irish-lush-pasture` / `--no-irish-lush-pasture` requires `--irish-living-meadow`. Exact Tevy CC0 one-metre lawn patches, native LOD1 and compatibility LOD2, source flowers/side meadow vegetation and real visual tread contact. No new physics bodies or score writes. Source data/rights/import receipts: `docs/source/irish-mosaic-tevy-v1/`. Native actual editorial and gameplay qualification are separate; not a release claim. Saved OFF and explicit negative remain authoritative.

### Irish contour habitat mosaic (held, default OFF)
`--irish-habitat-mosaic` / `--no-irish-habitat-mosaic` also requires Living Meadow but is independent of the source pasture flag. The deterministic world-metre field R/G/B/A supplies irregular grass vigor, optional actual broken hedge corridor, dry river/pond bank and flower potential. Low flexible source hazel coppice follows terrain contour with accessible gaps; sedge/reed and meadow grass roots remain on actual dry ground. Rowan mature assets are not instantiated; no new solid tree or physics body. Native visual budget bounded850/680k; compatibility420/320k. Exact gameplay/source and editorial render qualification remain separate. Existing solid tree/collision and score authority unchanged.

#### Actual solver tread memory (held refinement)
The source pasture's visual flattening now uses the existing real TireDeformableBody ground manifold (collider exactly world.surface), radial tread position/axle and true collision height. A supported solver point can create or extend one of 24 bounded short trail segments; airborne gaps never connect. Ground contact impulse and actual tire width determine the visual footprint; history recovers gradually. No simulation setter/score writes. `solver_tread_snapshot()` exposes source support count, actual point/width/impulse and active segment count. Source parser passes; moving/native qualification is separate.

### Irish whole-map field silhouettes (held, default OFF)
`--irish-broad-field-habitat` / `--no-irish-broad-field-habitat` requires contour habitat mosaic and transitively Living Meadow. Entire playable regional domain gets deterministic source-root field plans, connected contour edges with wide natural openings and actual low understorey around original physically responsive tree plan anchors. Actual topology-preserving Godot importer index sets (Hazel 86 leaf +128 stems +10 stool, source meadow/sedge/reed) form bounded global far geometry; same root transforms switch to detailed source near tiles. Far budget 5,600 roots/900k actual source triangles native, compatibility2,400/320k, representative roots distributed to every authored nonempty tile before optional density. Mature Rowan sources still not introduced as near solid ghost objects. Actual old physical trunks/colliders and score remain unchanged. No source gameplay or visual acceptance claim yet.

### Calibrated source close pasture (held, default OFF)
`--irish-pasture-render-detail` / `--no-irish-pasture-render-detail` requires true-scale source pasture and transitively Living Meadow. Real source lawn leaf atlas and exact world short grass/Grass001 PBR colors sampled at their original metric rotations/warp are softly blended; upward vegetation normals avoid harsh black-card clumps. Source opacity/mips preserved. Sparse smaller grass patch roots only on transitional physical DIRT earth exposure .57–.71; deep bare soil remains legible and actual surface friction unchanged. Native closest tiles switch the same exact root transforms to verified provider lawn LOD0 (4096 source triangles) with real generated importer LOD sets, hysteresis and unchanged native source1.48M triangle cap. Compatibility remains low source LOD2 under the existing profile. Independent older source flag OFF fallback unchanged. Actual artwork acceptance requires fresh native comparison, not source counts.

### Ireland whole-experience integration (held, default OFF)
These are independent review switches. The rolling landscape owns physical terrain;
the natural banks and far relief only operate with rolling terrain. Each option has an
explicit `--no-…` override and respects saved OFF.

| Review | Positive flag | Actual change |
| --- | --- | --- |
| Natural banks | `--irish-meadow-natural-banks` | Shared authored pond outline and asymmetric brook geometry, physical surface and render mask |
| Far relief | `--irish-far-geomorphology` | Adapted real-source relief and authored flank regions beyond the starter; not survey-exact Ireland |
| Approachable ramps | `--irish-starter-ramp-shoulders` | Seated physical tapered side/front approaches; original central ramp and rings retained |
| Flat carton | `--irish-starter-flat-cartons` | Lower, lighter physical cardboard packing; real contact and scoring remain authoritative |
| Scanned yard props | `--irish-starter-source-props` | Additional CC0 source finite shapes; requires yielding starter props |
| Natural distant pasture | `--irish-meadow-distance-habitat-review` | Metric habitat field moderates distant exposed earth while retaining actual soil and wet banks |
| Clear afternoon | `--irish-meadow-afternoon-review` | Original licensed 2K HDR, matching low sun and water reflection direction |

See [Ireland experience integration](docs/IRISH-EXPERIENCE-INTEGRATION.md) for
source provenance, integration gates, and separate editorial acceptance.

### Ireland whole-map visual and physical follow-up (all default OFF)
These are held review paths, not release claims. The explicit negative option is the
corresponding flag with the `--no-` prefix and takes precedence over saved choices.

| Review | Positive flag | Actual scope |
| --- | --- | --- |
| Pools and riffles | `--irish-meadow-pool-riffle` | Physical brook widths, asymmetric bank profiles, supported water meshes; natural banks required |
| Source sediment | `--irish-meadow-wetbed-review` | Actual submerged PBR mud/stone, matches active natural/pool mask; whole-map habitat, rolling terrain, visual water LOD required |
| Wildlife pockets | `--irish-wildlife-pockets` | Six real skeletal species in dry physically reachable habitats; desktop only |
| OpenGrass | `--irish-opengrass-renderer` | Pinned MIT renderer and terrain-aware real solver contact deformation; Living Meadow required |
| Common handheld mount | `--skate-standoff-review` | Fixed 2.35 m ordinary-tire physical standoff, same eye height/lens, handheld required |
| OPW field relief | `--irish-opw-field-relief` | Five native 2 m CC BY 4.0 survey-source field crops, protected starter/water, actual scale; rolling terrain required |
| Dense habitats | `--irish-dense-habitat-corridors` | Connected source hazel and sedge/reed banks with real open gaps; whole-map field silhouettes, mosaic, Living Meadow required |
| Mature woodland | `--irish-physical-woodland-corridors` | Actual source tree meshes and grounded registered physical wood colliders |
| Physics-clock experiment | `--impact-physics-clock-review` | Held diagnostic source; NOT qualified across render cadence. Keep OFF. |

The optional clear-afternoon HDR remains editorially held. Only its new optional HDR
resource is excluded from normal Web exports; the original cloudy panorama remains
available at its previous quality and the native optional experiment remains disabled
by default. Web pack acceptance is measured, not inferred from resource size.

OpenGrass source pin: version 0.3.1, commit b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094.
See `../docs/source/opengrass-v0.3.1/` for the audited upstream URL, SHA and license;
source code remains under its original MIT license. OPW source attribution
and exact extraction manifest: `assets/elevation/irish_opw_fields/`.

**Lower brook meander:** `--irish-lower-brook-meander` / `--no-irish-lower-brook-meander`. The independently measured actual dry game profile inspired the new lower route. It is an authored C² curve, not a surveyed Irish stream; the authoritative terrain bed, water site query and native mesh use the same source. The upstream x≤500, all existing pond levels and canonical dry shoulders, all 356 original native mesh stations and original fallback remain exact; nine terminal stations are appended downstream. Genuine tributaries require separate physical and render qualification, not painted water.

### Independent next visual draft (all OFF, not qualified)
- `--irish-meadow-water-optics-review`: rendered real sediment backdrop and physical water depth, for natural water/physical wetbed.
- `--irish-opengrass-art-calibration`: lower naturally arched source leaf silhouettes and real near/far visible transition; no density reduction.
- `--irish-opengrass-contact-calibration`: supported solver contact pressure affects only turf visualization, not physics.
- `--irish-ramp-earth-skin-review`: desktop visual natural earth and grass skin, unchanged collision and eight skill rings.
- Explicit negative forms take precedence, saved OFF retained. See [current draft gate record](docs/IRISH-WHOLE-MAP-FOLLOWUP-V5-DRAFT.md).

### Held Ireland whole-map reviews

These source reviews default OFF. They have not been approved for publication. Explicit negative CLI or saved OFF remains authoritative, and visual acceptance is independent of parsing.

- `--irish-field-patchwork-review` / `--no-irish-field-patchwork-review`: connected terrain-shaped field boundaries and diverse meadow interior. Requires dense habitat, broad habitat, mosaic and Living Meadow. Native actual MultiMesh readback and matched visual review pending.
- `--irish-clear-distance-fog-review` / `--no-irish-clear-distance-fog-review`: optional Forward+ lighter distant haze, requires meadow daylight. Actual isolated native contrast check passed; no physical world changes. Not available on Compatibility/Web.
- `--irish-far-geomorphology` / `--no-irish-far-geomorphology`: requires Rolling Meadows. Source is now actually invoked in both runtime terrain paths; explicit negative retains original terrain. Actual mesh/collision and paired route qualification passed, full landscape screenshot review pending.

### Additional held source-backed field and skyline reviews

- `--irish-mapped-field-pattern-review` / negative: real classified Irish field structure, requires dense/broad/mosaic/Living Meadow, independently selectable; mapped wins if valid and both alternatives are requested.
- `--irish-field-material-review` / negative: optional metric real-source field material, requires base whole-map meadow art and at least one independently effective field plan.
- `--irish-dingle-skyline` / negative: exact source-derived visual-only apron; requires Rolling Meadows. Source provenance in the included asset manifest.
- Each remains default OFF, explicit OFF wins and user save is preserved. No public activation.

### Held cinema/Skate controller reviews

- `--impact-fixed-space-gate-review` / negative: native actual Jolt solver/playback fixed-step clock without global time scale changes.
- `--irish-fixed-camera-presentation-review` / negative: one actual canonical unscaled 120Hz camera owner and independent interpolated physical render camera; requires fixed-space gate.
- `--skate-ready-operator-review` / negative: same crouched camera before and during actual launch with lag; requires handheld Skate. No physics or scoring change.
- All remain default OFF; native actual combined qualification and independent cinematic editorial review pending. Older exact RED preserved.
