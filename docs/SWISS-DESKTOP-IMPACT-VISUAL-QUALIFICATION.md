# Swiss impact cinema — honest native visual qualification

Runtime candidate `3f608d3b18884b874170d07155d392c89a1d1940` (direct published v0.4.6-preview `440c9b90f74aeed8bd1e540b7c3cb5632999c4ed`). This remains held; it is not a public release or a completed showcase.

## Reproducible real native route

Use the original Godot 4.8 stable official build, native Forward+ Vulkan and a **disposable new profile** for each arm. Never use your normal save. On Linux, from the exact candidate checkout, with the original official editor binary on PATH:

```bash
set -euo pipefail
test "$(git rev-parse HEAD)" = 3f608d3b18884b874170d07155d392c89a1d1940
test -z "$(git status --porcelain --untracked-files=no)"
godot --version # 4.8.stable.official.6b1d9928d
OUT="$(mktemp -d /tmp/tc-swiss-native-optics.XXXXXXXX)"
for arm in stock positive lens-off; do
  dir="$OUT/$arm"
  mkdir -p "$dir"/{data,config,cache,runtime}
  chmod 700 "$dir/runtime"
  opts=()
  case "$arm" in
    positive) opts=(--swiss-impact-orbit-review);;
    lens-off) opts=(--swiss-impact-orbit-review --swiss-impact-lens-off-qa);;
  esac
  XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" \
    XDG_CACHE_HOME="$dir/cache" XDG_RUNTIME_DIR="$dir/runtime" \
    godot --path godot --rendering-method forward_plus --rendering-driver vulkan \
    --resolution 1600x900 --windowed \
    --script res://tests/swiss_impact_orbit_review_qa.gd -- \
    --swiss-survey-detail --execute-swiss-impact-review-qa "--trace=$dir/actual.jsonl" "${opts[@]}" \
    2>&1 | tee "$dir/console.log"
done
```

This is the actual game scene, original Atlas placer selecting the recordless heavy truck with heading90/power10; named real source target SWISS-TARGET-7615. The fixture piggybacks on released public UI/placement and launch handlers; it does not inject tire velocity/pose, target or fake scoring after placement. It exercises authentic camera and solver, not a crafted replay animation. The QA intentionally uses call-level public navigation rather than claiming touch-only input. It asserts genuine score/contact/displacement and actual optical settings. This command produces console/trace only; it does not yet write camera frame images. Do not use any capture-mode or fixed-FPS override on the **native real-time qualification** command. The first unexpected red stops the shell script; preserve exact stdout/trace and do not silently repeat it.

A successful GPU result must additionally verify the actual selected adapter/driver from startup, actual configured graphical profile and render resolution, actual wall time of impact 4±0.65 s, native frame cadence, actual rendered comparison and no errors. Linux shell commands are the reproducible engineering example; a Windows/macOS qualified run needs equivalent disposable user storage and actual hardware identity. Current headless 165/165 (eight routes) plus56/56 (five preference phases) establishes deterministic optical/physics properties only. Actual selected contact52.671 N·s at9.916m/s, score494, positive actual 57mm f/3, lens OFF f/9, both283/283 pair framed, factor0.30 to1.0 restored. It does not show bokeh or prove desktop hardware wall timing. Previous v045 CPU software wall-time visual gate was RED (0.3–0.6 FPS; stock only eight frames) and remains RED.

## Separate native raster / timing witnesses

Implement a QA-only scene fixture on a new direct child, not production flags/settings. Extend the existing real public route with a bounded post-render observer. The scene and solver are identical, no synthetic geometry or camera position:

- Capture the real READY approach and accepted contact, followed by orbit phases0.2/0.8/1.5/2.5/3.5 unscaled seconds, and actual restored ground-level Skate. Stock and lens-off use same route; equivalent elapsed milestones are captured on stock.
- At each milestone wait for a real `RenderingServer.frame_post_draw`, require nonempty 1600×900 native image and actual camera/body render state. Record exact frame index/tick, actual monotonic wall timestamp, director view, full camera transform, tire/target geometry projection, actual CameraAttributesPhysical focal/f-stop/focus/EV/FOV, current rate, renderer/adapter, quality/flags, actual initialized lens shader uniforms and true solar visibility if any. Record PNG SHA256 and original actual trace accepted contact. No fake grain, flare, blur or composited collision.
- Use the existing null-safe lens observer; do not make uniform declaration presence equivalent to activation. Visible lens effects and framing require independent image review, not only numerical focal state.
- Reject any missing frame, source mismatch, changed physical ledger, unqualified profile, absent draw, camera cut/transient freeze, obstructed tire/target, unreadable scale or excessively dim shot. The contact pair should remain legible for at least 80% of central frames. Avoid claiming photorealism solely from a solver/optics pass.

### Offline rendered editorial capture (not real-time qualification)

The native `ImpactCinematic.frame_dt` intentionally measures wall clock irrespective of `--fixed-fps`; simply passing fixed FPS in native does **not** make its orbit deterministic. For offline film only, a separate QA child may add a narrowly guarded capture-clock seam parameter at the actual director frame clock: fixed 1/30 unscaled step iff the dedicated QA-only offline observer is present, verified native movie-writer mode requested, explicit capture output path, and no production caller uses it. No setting, save or published binary gains the seam. The ordinary runtime and solver remain unchanged; camera path remains the real director and no target/contact/scene state is rewritten. Actual QA route still drives original inputs, contact gate, lens and time ownership. Use 30 real rendered frames/s of capture presentation, preserve real physics ticks and actual same first-hit ledger; actual GPU wall intervals logged but not used to qualify cadence. Footage metadata explicitly records exact released source, exact QA overlay child, deterministic presentation clock, renderer, actual frame hashes and `real_time_performance_qualified=false`. Do not put that clip in a release showcase unless the release policy explicitly accepts this fixture provenance and actual visual editorial review qualifies it; never represent it as an unmodified exact-release real-time gameplay capture.

Native hardware path has **no clock seam** and no fixed-fps. Its real wall 4±0.65s and frame cadence are measured from actual engine/raster events; any missing cadence is RED even if offline frames look excellent. A separate GPU run is mandatory for real-time claims. The two results are never interchangeable.
