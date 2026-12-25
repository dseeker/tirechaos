# Swiss meltwater tarns and Everest cinematic director

## Feature and physics regression

Godot 4.8, Jolt, fixed 120 Hz, desktop Forward+. In this iteration Swiss
has four separate sculpted shallow meltwater sites, not a terminal lake:
upper at 63.3 m, mid at 40.1 m, optional east at 23.7 m, lower at 7.6 m.
The physical finish lies beyond all three central ponds. Actual terrain
mesh and contact coordinates determine when the tire encounters water.

The tests use real in-game controls. Natural summit launches can take
different downhill branches or leave the map; not every release must hit
all ponds. Example of a natural launch after the first-water slow-motion
pass: Monster, power 12 m/s, aim +2 degrees, traversed upper, mid and lower
ponds with 4 real skips and reached x=168.036 (finish 168). A separate
Standard release reached two distinct ponds, 3 entries and 2 skips,
then continued far downhill. Staged local probes at each site verified
actual physical water contact, upward skip velocity, score and ripples,
not injected contact flags.

28 alpine-specific assertions passed. The entire ordinary campaign passed
52 assertions; additional extreme 10, playtest 78, route sweep 8, open
world 16, transitions 10, controls 19 all passed, 221 assertions total.
Existing ordinary stage 4 prop/fixed collision assertion now accepts
actual water contact as a real physical encounter. The natural Everest
probe measured 24.03 m/s max speed, five jumps, 162.26 m total path,
16.68 m maximum clearance; 313/313 high-speed drone reveal samples held
the tire within the viewport, camera minimum clearance 0.839 m.

The water trace validator reports 26 entries, 22 exits, 26 spray events,
four consistent levels and a natural three-central-tarn valley finish.
Score conservation, event sequence and finite state are verified. No
score is reinjected by replay: the original bounded water event records
restore water clock, ripple rings and ballistic drop simulations.

## Rendering choices (official engine sources)

- [Godot advanced post-processing / reversed Z depth reconstruction](https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html):
  reconstruct view-space depth with INV_PROJECTION_MATRIX, instead of treating
  a nonlinear depth buffer as metres.
- [Screen-reading shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html):
  use opaque-pass hint_screen_texture / hint_depth_texture, mipmapped
  sampling, and reject distorted refraction samples that would sample
  a foreground object.
- [Environment rendering / screen-space reflection limits](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html):
  lake material uses a bounded scene-depth reflection ray march plus HDRI
  sky fallback for missing/off-screen geometry, not an assertion that
  transparent water receives built-in SSR. Actual mountain reflections
  can appear only when present in the opaque screen; no offscreen planar
  reflection pass.
- [Spatial shader reference](https://docs.godotengine.org/en/4.8/tutorials/shaders/shader_reference/spatial_shader.html):
  Forward+ shader samples actual terrain triangle depths with computed
  shore masks, Beer-Lambert-style absorption, water (eta≈1.33) Fresnel
  reflectance, small multiscale wave normals, shore foam and waves driven
  by actual collision events. This approximates water optics; it is not
  a fluid solver.
- Spray assets are original procedural geometry: bounded direction-sensitive
  ballistic elongated droplets, fine billboarding mist, and actual-contact
  ripple foam. No third-party model or texture added by this pass; existing
  Poly Haven snow-field sky panorama reused.

## Reproduce

Run `godot --headless --path . --fixed-fps 120 --script tests/descent_alpine_water.gd -- --capture-mode --low-quality --trace=/tmp/alpine.jsonl`, then
`python tests/validate_alpine_water.py /tmp/alpine.jsonl --require-natural-finish`.
Native capture script is `tests/descent_alpine_views.gd`; `--capture-stage=4`
is capture-only direct load, `--local-only` captures a clearly labeled
staged impact, `--everest-only --capture-stage=5` captures a real summit
release. Native software Vulkan may be memory-intensive when multiple
agents render concurrently. Do not equate any software screenshots to
real GPU performance.

Native validation: 1152×648 Forward+ software Vulkan low-quality capture
`03-swiss-local-physics-skip.png` successfully rendered the actual staged
lower-tarn skip, 50.9 km/h, +200, HERO 0.3×, estimated 147.75 N·s response
impulse and 17.73 kN per-tick force. A genuine local water-entry/exit and
splash trace passed; this image is not represented as a natural summit run.
Low-quality switches were used to avoid concurrent software-render OOM,
not as an assertion of production-quality lighting or real-hardware FPS.

### Integrated visual/animation regression: natural route coverage (2026-12-25)

The original four release candidates missed the valley in the integrated Ireland visual/animation build (`dfd85540`), although separate water interactions and Swiss collision geometry remained valid. A straight natural Monster release at 13 m/s was independently observed to visit central sites 0, 1, 3 and actually finish (x=168.007, four skips; `VALLEY REACHED` telemetry). Expanded the bounded player-input probe to include that proven release plus nearby ±1° headings, while preserving all original candidates. The actual complete regression selected Monster at 14 m/s, +1°, visited [0,1,3], five skips, x=168.016, 180.221 m distance, 2413 score, and emitted `VALLEY REACHED`. The finish assertion now additionally requires actual valley position, RESULTS and no failed run. All 28 assertions passed. The independent trace confirmed 29 physical water entries/sprays, 23 exits, unchanged four pond levels (63.3,40.1,23.7,7.6 m), genuine central-site valley completion, and sequence/finite-state/score conservation. Local explicitly staged crossing probes and true natural summit routes remain separate. No game/physics, water-level, score, or geometry changes were needed; this is improved coverage of real launch input space, not a bypass or synthetic contact.
