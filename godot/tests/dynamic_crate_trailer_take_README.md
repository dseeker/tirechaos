# Held dynamic giant tire / real timber impact marketing take

**Status: source-only, no rendered movie or actual new scene acceptance.** The existing frozen Everest target is a separate staged shot. This fixture instead targets a real authored *moving* timber crate using the existing real `DescentTarget.MovingProp` path. It borrows the actual read-only eligibility approach from `career_giant_impact_qa.gd` and actual crate line-of-sight fixture from `impact_camera_hosted_views.gd`. No new runtime path beyond previously isolated editor-only capture clock.

Default actual Monster Truck (205 kg, 1.676 m diameter, wide tread) should show the crate panel scale more clearly than the 4.029 m ultra. Explicit `--capture-tire-index=14` permits the actual 4700 kg Ultra for a separately labeled take. Reject any missing actual tire loadout or unlocked-eligibility fixture. The developer-staged start chooses an existing crate with unobstructed actual physical ray, adequate terrain grade, and no prop overlap at the actual tire collider pose. Starting speed 100 km/h tangent to terrain and physical angular velocity are declared; no contact or target mutation, fragment, scoring, camera/physics override after release. Tracking initialized at staged location prevents a scripted jump from creating swept collision or false path. No natural playthrough claim and no persistent career progress. If actual approach fails, preserve rejection and choose another source-backed legal location instead of injecting events or fragments.

Capture exact 150 actual 1280×720 consecutive native Forward+/Vulkan viewport frames at fixed logical 30fps. Actual game camera directs each frame after release. Existing scene optical pass preserved; HUD hidden. Required independent actual trace from `LabTrace` records named `career_hit`, actual direct `career_moving_prop_impact`, `career_moving_crate_release`, positive solver impulse and actual contact speed >=90km/h. Actual panels come from the game cinematic target fragment references and actual rigid-body debris container (not particle meshes); require at least three distinct panels moving >=.40 m from their first actual observed pose, peak >=2m/s, >=3 frames in view and projected >=8px, plus >=10 promising full tire/contact panel frames. Actual angle, full silhouette/close framing, terrain clearance, four-second slow-motion completion and restored time, consecutive process/physics ticks and raw image uniqueness remain acceptance checks. Center frustum/projected geometry witnesses do not prove occlusion-free visible art: separately review actual images and entire decoded clip visually; reject bland, distant or unclear fragments even if numeric gate passes.

Future approved native actual run, isolated user data and new output directory, no overwrite:

```bash
OUT=/absolute/new/dynamic-crate-take
SOURCE_SHA=$(git rev-parse HEAD)
XDG_DATA_HOME=/absolute/new/isolated-game-data \
  godot --path godot --rendering-method forward_plus --rendering-driver vulkan \
  --resolution 1280x720 --fixed-fps 30 \
  --script tests/dynamic_crate_trailer_take.gd -- \
  --capture-dir="$OUT" --capture-source-sha="$SOURCE_SHA" \
  --trace="$OUT/runtime.jsonl" --trace-stride=1 --capture-tire-index=11
```

Optional MovieWriter can record raw audio with startup frames, but exact sync/trim and valid actual evidence must be verified before publishing. Retain all failed runtime logs, raw frames and capture JSON. No generated motion, synthetic outcome, static repeated frames, or soundtrack claim. Native real GPU preferred; software render may exceed practical CI time.
