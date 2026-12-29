# Release showcase scenery variants — exact source, opt-in capture profile

Status: QA source candidate; no rendered acceptance or genuine route proof yet.
This is not a new game mode or a visual default change.

Run only from an exact released source commit or the explicitly whitelisted
QA overlay for that release. A separate raw directory is required. The wrapper
does not publish, make a final montage, or assign acceptance.

```bash
godot/tools/capture_release_scenery_variants.sh \
  --tag v0.4.5-preview --commit a03888ca39db3a1d408dfcca55c02ece1f3dced8 \
  --out /tmp/irish-native-review --scene irish \
  --views skate,formation-drone,wide --device software --quality 3 --atmosphere 0
```

Per camera the wrapper first uses the independently isolated **actual** headless
route. It saves logs and actual trace even if qualification fails, refuses
native pixel capture for that failed camera, and independently validates native
raw frames only after the actual route passes. One scene per invocation; three
native attempts are individually bounded (1000 s, headless 120 s each). Use a
70-minute outer bound for the full three-view batch. Do not retry a rejected
route blindly. Rendering is the actual release camera and scene: fixed
editor-only cadence with measured ticks, no imposed camera transform, tire
teleport, score insertion, generated frame, crop, synthetic shake or
post-render fake optics.

| Scene | Candidate source visual profile | True selected wide view |
|---|---|---|
| Industrial | Authored full tutorial, source Film/Ultra + texture request; no scene-specific solar override | Actual Overhead, public C2 |
| Ireland | Actual released optional mapped foothills, regional source, photo-scan details, contact-grade, camera source contact shadows and stable vegetation | Actual broad Drone, public C4 |
| Highland | Released regional terrain/material, photo-scan details, contact-grade, stable vegetation | Actual broad Drone, public C4 |
| Dolomites | Released native geographic survey named bundle, photo-scan details and stable vegetation | Actual broad Drone, public C4 |
| Caldera | Released eroded radial, lithofacies, refined lava art, optional photo-scan details and actual source contact shadows | Actual broad Drone, public C4 |
| Swiss | True-scale surveyed source, optional surveyed cinema lighting, photo-scan details and source contact shadows | Actual automatic Cliff Reveal, only when source terrain/airborne conditions trigger it; no claimed manual Vista |
| Everest | True-scale source, survey relief, surveyed cinema lighting, photo-scan details and source contact shadows | Actual automatic Cliff Reveal under same source constraints |

Formation Drone and Skate use distinct released C camera selection and separate
natural runs. For Swiss/Everest wide takes the actual camera may naturally
transition after the released 1.65-second Cliff Reveal hold; require at least
34 actual qualifying frames, scene-scale subject visibility, deep-focus source
optics and a real high-speed movement sample. This is intentionally different
from five seconds of guaranteed manual wide framing, which the released
director does not provide. Natural route may legitimately have no Vista; that
candidate is red, not staged success. A separate staged genuine airborne
Vista/impact candidate must disclose the initial tire state and independently
qualify.

Scene flags are source requests, not claims that every feature visually
activated. Per take report includes actual world script and experimental
registry state, real camera transform/FOV, active per-frame source optics,
native raw PNG hashes, real scene trace, independent validation. Grain is
actual stable native sensor shader grain, not fake moving film noise. Actual
solar/dirt optional `--require-sun` only with source sun projection/probes and
native active uniforms; rendered visibility still needs human/visual review.
Actual motion/film shader snapshot retained per frame. Native atmosphere is
separate opt-in only on Ireland/Everest; source surveyed sky/occlusion is kept
with default atmosphere 0. No Terrain3D flags: current release explicitly
holds that preview on native raster stability, despite source availability.

Film/noise source effect readback is not proof of artistic quality. Do not
present a natural scenery shot as a collision, nor a wide shot as close
physical impact. User-facing package requires independently reviewed action,
surface, Avalanche and trial footage; overlay shots alone are not a trailer.

## Separate staged Everest vista candidate (not a natural launch)

```bash
godot/tools/capture_release_scenery_variants.sh --tag v0.4.5-preview \
  --commit a03888ca39db3a1d408dfcca55c02ece1f3dced8 \
  --out /tmp/everest-vista-staged --scene everest --views wide \
  --staged-vista --device software --quality 3 --atmosphere 0
```

Actual source DEM audit identified candidate subject `(-100,3716.4,-45)`
with incoming velocity `(-35,-15,0)` m/s. Immutable source ground at initial
horizontal point is 3671.4m in local datum, ~45m clearance before tire radius.
Source geometry's modeled gravity-only screening suggests uninterrupted falling
over the rugged western slope for at least three seconds; this is preflight
screening **not actual Jolt or rendering**. A real legal release first launches
the eligible read-only monster truck tire, then the fixture stages only its
declared initial transform/velocity/spin. No camera pose, target transform,
score, force, time or light is imposed. The released automatic Cliff Reveal
view remains in control. Actual source trace must contain a real air-moving
Cliff Reveal sample and actual body path must show >20m vertical drop and
≥34 genuine airborne frames. Rejected if any native source camera/framing,
actual cadence, physical motion or lens witness fails. This staged vista
is separate from actual named-target impact and from all natural scenery
camera-pair footage. No marketing acceptance is inferred.

## Separate low-sun Ireland Skate candidate (real source optics)

```bash
godot/tools/capture_release_scenery_variants.sh --tag v0.4.5-preview \
  --commit a03888ca39db3a1d408dfcca55c02ece1f3dced8 \
  --out /tmp/irish-skate-solar --scene irish --views skate \
  --solar-route --device software --quality 3 --atmosphere 1
```

This is an explicitly selected **low-sun look**, not release default or a
measured weather condition. The released atmosphere source has a real
`--atmosphere-pilot-elevation=14` control: original azimuth retained, actual
directional sunlight and source analytic sky set to a low elevation. It is
not an overlay added during montage. Use `--atmosphere-pilot-analytic-only`
for the actual released bounded sky shader. The actual legal natural SUV
launch uses radial direction slider **260°** at the real mapped foothill
start. Immutable source height screening estimates −6.26m over the first
100m; this is only terrain screening, not actual motion qualification.

Actual source Skate camera's low-eye offset points approximately 50° off route;
this direction should place the released source sun near its field of view.
No camera movement, model/target relocation, additional force or score is
scripted. Independent headless geometry evaluates actual current camera
projection, actual directional-light source UV/altitude, real collision ray
and terrain clearance; headless lens overlay is disabled by released runtime,
so this cannot attest actual flare. Native capture independently requires
the runtime LensFX source geometric probes plus actual active sun and dirt
uniforms for ≥20 frames, with actual source sun elevation ~14° and
20+ independently clear direct-sun observations. This still requires visual
review of actual pixels and artistic legibility; no claim based solely
on shader activation.

For a separate natural contrast shot in Ireland, keep the same mapped source
assets but use `--scene irish --views formation-drone,wide --atmosphere 0`
with the actual high landscape/drone director rather than this low-sun source
profile. If any camera route is not genuinely qualified, no native pixels for
that attempted camera. Do not combine source-light profiles as same-shot A/B.

### Source optical overlay L comparison

After the 150-frame moving take, only if the final actual frame has active
native flare and dirt, the QA fixture pauses and sends the released public
L input handler. It captures a **separate** actual full framebuffer with the
source optical overlay off, verifies unchanged physical snapshot/camera/FOV,
records source L-off/L-on trace and restores the original allowed state.
The original final moving raw frame is the ON image, no new or substituted
frame. The separate OFF PNG is independently decoded/hashed and must be
different, actual draw counters present. This is the entire source optical
overlay toggle (grading, distortion, glare, dirt, motion), not an isolated
flare-only control or pixel-identical temporal raster history. If the
comparison isn't genuinely available, the metadata explicitly explains why.
No visual quality claim before viewing both actual pictures. Native uniforms
that are null/uninitialized (including READY or hidden lens) are explicitly
recorded as unavailable/inactive, not coerced into measured active values.

**Actual v045 Irish solar native artifact audit:** the earlier generic
quality summary chose an offscreen Garage showroom SubViewport directional
light via scene-wide energy ordering. Its 3500-lux field is not gameplay
source sunlight. The real runtime LensFX and independent actual camera
geometry consistently witnessed the correct MountainWorld source sunlight
47,950.7 lux, 14° and 3 clear probes per frame, and the same-pose source L
comparison is valid. Do not cite that erroneous old quality field for
contact-shadow calibration. The revised QA specifically chooses the actual
LensFX-bound gameplay-world direct light (same World3D, scoped to gameplay
root) and independently matches its actual lux/direction to the true
per-frame physical sun witness before any next accepted solar take.
