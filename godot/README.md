# Tire Chaos: Reforged — Engineering notes

[Game showcase](../README.md) · [Player guide](../docs/PLAYING.md) · [Roadmap](../ROADMAP.md)

**Current v0.2 preview:** `project.godot` opens `scenes/descent_next_gen.tscn`, the 15-class earned career with score and unique-hit gates, automatic three-second return and geographic Everest. See [current career architecture](NEXT-GEN-CAREER.md), [Everest integration evidence](benchmarks/descent/everest-nextgen-stage/README.md), [visual quality](DESKTOP-VISUAL-QUALITY.md) and [the v0.2 implementation delta](DESIGN-TRACEABILITY.md#v02-preview-implementation-delta-supersedes-older-status-rows-above). All modes share the Main Menu/F8 and universal Escape pause.

The remainder of this engineering document preserves the earlier miniature six-stage **legacy** regression reference and physics/visual development history. Its ten-tire catalogue, scaled Everest and progression details are historical, not instructions for the current player-facing career. For the actual controls and release entry point, use the player guide above.

## Historical miniature campaign reference

The actual game direction is a tire launched from a mountain, gaining speed under gravity, hitting objects on the descent, and creating cinematic destruction. The original source documents in the repository establish that emphasis (README.md, AGENTS.md, ROADMAP.md, LevelGenerator.ts, ScoringSystem.ts and CameraDirector.ts); the complete GAME_DESIGN.md referenced by the roadmap is not present in the checkout. The six-stage progression follows the owner's clarified vision: Ireland through Everest, with an optional industrial tutorial. The repository README and AGENTS identify all five original tire classes, and ROADMAP explicitly calls for unlock progression; the separately referenced full GAME_DESIGN.md is not present in the checkout. The latest design emphasizes free-choice launch headings, mountain-sized Plinko-style physical interactions, and cinematic impact HUD. This is Godot 4.8, desktop-first; it supersedes the older Babylon.js game, preserved in Git history. Browser export uses a separately staged Compatibility profile.

### Legacy reference scene

Import `godot/project.godot` in Godot 4.8 Standard. F5 opens the current career; explicitly open `scenes/descent.tscn` and press F6 to run the historical miniature campaign. The game is offline. See [desktop GPU playtest](GPU-PLAYTEST.md) and [browser/desktop export](WEB-DEPLOYMENT.md).

| Stage | Theme | Modeled descent | Route length |
|---|---|---:|---:|
| 1 | Irish Meadows: gentle green hills, dry stone walls, farm targets and cows | 17 m | 122 m |
| 2 | Highland Run: woodland hares, exposed moor and steeper slopes | 29 m | 128 m |
| 3 | Dolomite Descent: steeper rocky alpine terrain and supply outposts | 47 m | 144 m |
| 4 | Caldera Run: basalt, crater ridge, active lava heat hazard | 62 m | 162 m |
| 5 | Swiss Alps: snow/ice, transition to grass, glacial lake with buoyancy/drag and water skipping | 78 m | 180 m |
| 6 | Everest: multiple sharp continuous drops and high-speed tumbling | 145 m | 219 m |

These are scaled game physics courses, not geographic elevation models or real-world altitude simulations. All six use real collidable terrain meshes with local traction, asymmetric cross-slopes and gully/ridge geometry, with 27 target opportunities spread across irregular clusters. The terrain is a 360 × 240 m physical map, not a racetrack: throw in any heading (±180°), follow no predicted line, hit obstacles or go off the actual terrain edge. A short directional arrow is only a launch indicator, not a trajectory promise. Three fixed boulders begin in Ireland and 38 populate Everest; field stone walls are short, collidable, disconnected sections with wide traversable gaps. The broad valley destination is not a guard rail. Going outside the terrain fails the run and awards no distance bonus; earned impact scores persist across retries, but a failed run cannot clear the stage. Each stage allocates five shots, and cleared targets persist across retries. Crates, barrels and stones fragment with material-specific effects and chain reactions. Cows and hares hop away and recover rather than fragmenting. Airtime, lake skips, distance and combo multipliers (cap 5×) reward varied play. Lava exposure overheats the tire. Water score is tied to actual entries and speed rather than every submerged frame.

- Aim/power sliders or drag in the game view, release to launch; short launch-direction indicator and camera rotates to show the chosen heading. Space launches or continues. 1–9 and 0 select the ten earned tire types. Standard starts unlocked; earn additional tires through campaign progression. Earned types and the furthest cleared stage persist locally; reopening resumes the next stage. Practice (F1–F6) makes all ten available without changing campaign unlocks; F9 starts a fresh campaign with earned tires. C cycles auto director and manual chase, GoPro, drone, overhead, hero, launch; P pauses with velocities preserved; R restarts; V plays captured highlight replay after a run. F1–F6 are explicit practice shortcuts, M mutes procedural Foley, F10 tutorial, F11 fullscreen, F12 settings, and F7 actual native screenshot/performance report.
- Time-limited automatic collision slow motion, immediate hero framing and return to chase, high-speed airborne drone shots, camera obstruction avoidance and FOV changes. The redesigned HUD displays real speed, RPM, heading, path length, top speed, score progress, combo multiplier, camera and terrain state, next unlock, incoming impact speed, impulse and an estimated average impact load. The load is the modeled velocity change × tire mass divided by the nominal physics step; it is not exact solver peak force. Highlight replay stores tire/camera transforms, target visibility and fragment transforms; it is a visual replay, not resimulation or shareable video. Fragment count is capped, so very long replays can omit evicted early pieces.
- Opt-in local telemetry: `godot --path . -- --trace=user://descent.jsonl --trace-stride=1`; physics samples plus launches, contacts, scores with stable target IDs, surface transitions, water events, wildlife reactions, lava heat failure, terrain boulder/wall deflections, impact speed/estimated impulse and load, tire unlocks, airtime/style scoring, camera cuts, slow motion, pause, replay and run/stage lifecycle. Each scene transition preserves the earlier JSONL and writes a numbered sibling session instead of truncating it. Logs never leave the device unless exported by the player. Not a complete trace of internal solver contacts.

## Visual pipeline and research

The first lab proved physics but had placeholder art. This slice uses real CC0 photographed PBR texture sets and optimized imported GLB props (see [asset sources](assets/ASSET-SOURCES.md)), physically scaled directional lighting and HDR sky environments, terrain slope/height-oriented blend masks, material detail, mipmaps, roughness/normal maps, fog, SSIL/SSAO and glow in native Forward+. Mesh LOD generation and cell-partitioned MultiMesh instances reduce work for distant scenery. The director uses variable focal framing, real-time obstruction ray tests, physical focus distance, bounded shot duration, and compensated exposure for hero shots.

References (official Godot 4.8 documentation):
- [Rendering methods/features](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)
- [Physical light and camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html)
- [CameraAttributesPhysical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html)
- [Environment rendering, AO, GI, fog](https://docs.godotengine.org/en/4.8/classes/class_environment.html)
- [SDFGI](https://docs.godotengine.org/en/4.8/tutorials/3d/global_illumination/using_sdfgi.html)
- [3D performance](https://docs.godotengine.org/en/4.8/tutorials/performance/optimizing_3d_performance.html)
- [Mesh LOD](https://docs.godotengine.org/en/4.8/tutorials/3d/mesh_lod.html)
- [Texture streaming](https://docs.godotengine.org/en/4.8/tutorials/rendering/texture_streaming.html) — world projected textures need custom streaming feedback; not yet enabled.

### Production roadmap / quality gaps

This is a playable visual vertical slice, not AAA finished art. The next visual bar is composition, believable terrain erosion, denser native meadow foliage and proper snow/ice/ash accumulation, higher resolution close-up textures, material macro variation and triplanar cliff blending, physically accurate rubber tread relief/sidewall markings, authored destructible props and structures, breakup-specific pieces instead of simple fragments. Impact dust, splash particles and original procedural impacts/rolling Foley now exist. Add dynamic wind, snow/ash, skid decals and improve particle materials; improve terrain LOD and vegetation batching before increasing draw distance. HDR exposure/color grade and camera focus should be tuned with reference frames and hardware; validate SSR for wet/ice, use SDFGI or baked lighting only after profiling, and consider compositor-based selective motion blur, not a heavy global gimmick. No GPU timing has been measured on the cloud software renderer.

Gameplay next: larger more varied handcrafted open mountains, authored wildlife animation, more stage-specific targets and destructible structures, deeper tire-specific handling, final victory summary, achievement list, richer tutorial and exported shareable highlight videos. The campaign uses Jolt hybrid rigid body and shader contact deformation; true soft-body remains in the lab because the previous tests found severe shape retention issues in four of five tires. Use a structurally reinforced carcass/sidewall model and physical validation before promoting it into the scored campaign. The campaign has original procedural non-musical Foley; it has no music. Audio has not yet been auditioned on real hardware. No production-ready claim.

## QA

Run `godot --headless --path . --editor --import --quit` once first, then:

```sh
godot --headless --path . --script tests/descent_playtest.gd --fixed-fps 120 -- --capture-mode --low-quality --trace=/tmp/descent.jsonl
godot --headless --path . --script tests/descent_controls.gd --fixed-fps 120 -- --capture-mode --low-quality
godot --headless --path . --script tests/descent_campaign.gd --fixed-fps 120 -- --capture-mode --low-quality --trace=/tmp/campaign.jsonl
godot --headless --path . --script tests/descent_extreme.gd --fixed-fps 120 -- --capture-mode --low-quality --trace=/tmp/extreme.jsonl
godot --headless --path . --script tests/descent_transitions.gd --fixed-fps 120 -- --capture-mode --low-quality
godot --headless --path . --script tests/descent_open_world.gd --fixed-fps 120 -- --capture-mode --low-quality --trace=/tmp/open-world.jsonl
godot --headless --path . --script tests/descent_route_sweep.gd --fixed-fps 120 -- --capture-mode --low-quality --trace=/tmp/routes.jsonl
# Use a fresh isolated XDG_DATA_HOME, without capture mode, for persistence QA:
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script tests/descent_persistence.gd --fixed-fps 120 -- --low-quality
python3 tests/validate_descent_trace.py /tmp/descent.jsonl
python3 tests/run_qa.py
```

With a native display and Vulkan: `godot --path . --resolution 1280x720 --script tests/descent_playtest.gd --fixed-fps 120 -- --capture-mode --capture-dir=/path/to/frames`. Offline capture disables the render loop between frames; screenshot performance is not a real-time benchmark. Use `tests/descent_hud_views.gd` for the campaign launch interface and a real physics/camera/impact HUD capture. `--local-contact` is an explicit reproducible local collision setup; no scoring or impact response is injected. Use `tests/descent_views.gd` for native summit frames and `tests/descent_action_views.gd` for real summit-launch lake/airborne frames (capture only; not a performance benchmark). For reproducible close-up feature scenes, pass `--local-feature-views` to explicitly start at the water approach / cliff edge. Headless checks cover real downhill physics, score, combo, automatic slow motion, actual UI pointer and keyboard controls, all five tire classes, replay, and stage retry/advance. The prior lab QA suite now explicitly opens the lab rather than the project main scene.

Current open-mountain validation: 200 headless assertions passed (78 stage gameplay/replay, 54 campaign progression/unlocks, 19 controls, 10 transition/mute, 10 terrain features, 16 open-world/impact, 8 route divergence, 5 persistence/trace retention). The full campaign traces include 23 hero-to-chase transitions and the four correct unlocks. The same tire/power at five release angles in Highland Run generated different endpoints and scores, including 32.8 m lateral travel and a collision with a fixed boulder. The previous narrow 21 m side rule is gone. Standard reached the Swiss valley on a normal headless summit launch with three water skips and a top speed of 68 km/h. A normal Monster Everest launch traveled 131 m, hit 89 km/h and recorded four airtime awards in the final tests; other launches traveled farther. Separate, explicitly staged local feature tests verified water entry, lava overheating, wildlife recovery, real fixed-boulder collision, and real out-of-map failure. See `benchmarks/descent/open-mountain/`. Exact outcomes vary because the physics simulation is not promised to be deterministic across execution contexts. Rendered views on the software Vulkan device are not real-time performance benchmarks. `tests/validate_descent_trace.py` checks event sequencing, target uniqueness, finite state, score conservation, unlock uniqueness, and impact metric consistency.

### Design coverage

The living-mountain iteration adds branching physical geology, separated
target pockets, procedural articulated flock encounters with relative swept
collision and mass-based impulse, grazing body motion, 2K photographic PBR
meadow/stone scans, wind-bent grass cards, a vector sports-style HUD and
layered spatial Foley. See [DESIGN-TRACEABILITY.md](DESIGN-TRACEABILITY.md)
for coverage of the supplied original ten-tire / Avalanche / mini-game
specification and newer product decisions. Remaining items are not represented
as finished. Native screenshot and automated QA evidence is stored separately.

### Desktop settings

Press `F12` from any mode to open the settings overlay and pause play. Adjust master, impacts, rolling, world ambience and 3D render resolution/MSAA; the choices save independently of campaign progress. Lens intensity changes the optical depth of field and optional radial fringe; gentler camera controls reduce orbit sweep, shake and optional GoPro cuts. `Esc` returns to the previous pause state. Performance, Balanced and Cinematic profiles actually change the native viewport (60%, 80% and 100% render resolution respectively), not the HUD scale. Real hardware performance still needs validation.
