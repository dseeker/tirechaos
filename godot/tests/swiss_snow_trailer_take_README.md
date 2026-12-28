# Held actual geographic Swiss sustained powder / rut trailer take

**Status: source-only, parser pass only; no actual new rendered video or contact/route acceptance.** Separate shot from pond take. Uses actual `swiss_nextgen_stage.tscn`, real sourced SwissTerrain topography and surface classification, actual SnowContactFX solver contact interface and existing powder/rut materials. Read-only actual Monster Truck 205kg fixture; ordinary stage attempt established, then declared staged 18m/s (64.8km/h) tangent downhill momentum and wheel spin before next physics tick. Not natural launch power or an earned playthrough. No new runtime modifications beyond inherited explicit editor-only fixed unscaled timeline from previous take.

Bounded pre-release route search samples actual terrain around true summit/ridge and existing release anchors. Candidate corridor must be continuously real `POWDER` on measured terrain for 112m, downhill 12–65m and modest normal variations, no water/ice/grass/rock, actual geographic bounds. Real cylindrical footprint seated on actual terrain with collider overlap and authored prop ray checks. Reject if no actual valid route or actual tire subsequently deviates from useful powder; never change terrain or inject contact/score/effects. Public C three cycles selects actual close manual Skate before release; after release only actual game stage physics/camera/EverestScaleDirector and contact observers run. Actual per-physics-tick LabTrace required (isolated capture folder).

150 actual 1280×720 consecutive native Forward+/Vulkan viewport images, fixed logical 30fps. Actual positive Jolt snow manifolds, actual fresh per-frame cumulative contact/emission deltas, >=80 physical powder contact samples and >=120 emitted visual powder, meaningful continuous fresh snow emission and measured pressure, actual pooled particle data/instance alpha/geometry. Sustained >=60 actual projected plume+tire frames, peak projected cloud instances >=24, actual lateral spray spread >=0.8m and height >=0.45m. Existing powder billboard shader has procedural textured wisps (not a photographed powder sprite); actual rut shader and snow texture asset verified in runtime. Visual plume is contact-driven, not physical snow collisions; independent actual rendered full-clip review mandatory to establish visibility/occlusion and cinematic quality.

Actual contact-derived rut geometry: >=20 stamps, measured visual depth and shoulder relief, actual latest mesh vertices/footprint width tied to real tire width and projected trail near tire in >=30 frames. Collision displacement explicitly remains zero (visual rut/compaction only, **not terrain physically deformed**). Actual continuing downhill roll at end, >=30m physical path, >=25m forward progress, >=3m altitude loss and tire continues >=3m/s, no stop/teleport. Actual camera close low Skate, full tire, real terrain/sphere safety and normal-time recovery. Reject missing/duplicate frames, no real contacts, weak ejection/trail, hidden or distant subject, or incomplete continuation. Review real image sequence separately; telemetry/geometry alone is not photo-real or marketing acceptance.

Future approved native actual run, new output path and isolated user state, no overwrite:

```bash
OUT=/absolute/new/swiss-snow-take
SOURCE_SHA=$(git rev-parse HEAD)
XDG_DATA_HOME=/absolute/new/isolated-game-data \
  godot --path godot --rendering-method forward_plus --rendering-driver vulkan \
  --resolution 1280x720 --fixed-fps 30 \
  --script tests/swiss_snow_trailer_take.gd -- \
  --capture-dir="$OUT" --capture-source-sha="$SOURCE_SHA" --trace="$OUT/runtime.jsonl" --trace-stride=1
```

Keep actual failed/raw event logs, frame images and manifest. Optional MovieWriter audio includes warm-up; exact sync/trim and actual acceptance required, never infer from source. Physical GPU strongly preferred. No hosted dispatch, synthetic footage, scoring/contact emulation, duplicate frame interpolation or soundtrack claim.
