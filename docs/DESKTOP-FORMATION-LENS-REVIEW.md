# Formation Drone measured cinematic optics experiment (held)

Separate optional native Forward+ lens-only experiment from exact
3f608d3b18884b874170d07155d392c89a1d1940. Default OFF typed registry
`formation_lens_adaptation`, `--formation-lens-review` /
`--no-formation-lens-review` explicit negative wins. Existing saved
choice and real Reduce Motion remain respected; unsupported native
renderer and Web keep original camera. Existing default Skate, source
camera motion, Formation orbit and flight geometry, all actual tire
bodies, input/physics/score/time/save remain unchanged. No new auto
camera cuts, no global lens/renderer/quality changes, no live
gameplay or release qualification.

## Concrete source gap and implementation

Original FormationDrone already moves through a continuous measured
near/far and high/low orbit, smooth heading/yaw and terrain collision
avoidance. Original DescentCamera always requested 28mm f/9 deep focus
for every Formation view. New career-only optional optics reads actual
post-safety camera pose/distance/elevation and actual source tire
mesh envelope (authored AABB including existing cull margin and
mounted mesh fitting children, conservative enclosing sphere across
all tire orientations; actual mesh geometry unchanged). Source envelope
is computed at existing tire build/rebuild only when supported and
requested, not per frame. Existing Formation positions/orientation,
terrain queries and smoothing never changed.

Measured camera excursion relative to existing actual near/far radius
gives near wide action view (24mm), high/far landscape wide/deep (up to
30mm), and a lower mid-distance moving telephoto window (up to72mm;
50–72 only when actual subject fits, shallow f/3.8 target where
appropriate). Actual camera-local source depth/offset and effective
viewport aspect compute a conservative optical cap that keeps the
entire conservative sphere's bounding cube within 82% normalized
projection area. True actual camera projection and all8 conservative
source envelope corners are checked after real CinematicLens physical
focal/focus/aperture easing. Near-infeasible source pose falls back
to original 28mm path (no claim of full framing). If a valid plan's
actual lens has not eased quickly enough, its existing physical focal
cap may widen the lens; if actual frustum still fails, a wide optical
safety fallback targets deep focus, never moves/cuts the camera.
Actual safety and unresolved flags exposed only for active experiment;
negative director snapshots stay unchanged. Hysteresis controls
detail entry/exit instead of hard switching the real camera.
Source lens strength/film look remains existing physical policy.
No claim of a true physical optical rendering from headless geometry.

## Actual controlled source camera proof

`godot/tests/formation_lens_review_qa.gd` acquires actual Irish
Free Exploration via real Hub/menu and actual public map selection
of child bicycle or ultra mining tire at the source's actual existing
default legal map site; verifies actual selected frozen READY.
Then invokes exact original READY camera initialization (no actual
body writes) and two genuine public C camera inputs selecting Formation.
2400 synchronous fixed120 actual source-camera updates in original
real stage World3D at frozen true tire position and velocity. This is
controlled actual camera implementation proof, not a moving gameplay
route, not real displayed FPS. Capture actual source positions, source
frozen body/frame/score/clock/save before/after, actual camera
pose/projection/lens/framing for every update. Positive must see true
near wide, far wide/deep and real fitted 50mm+ shallow focus,
with all valid plans actually fitting full conservative source corners.
Unresolved near-source plan fallback and safety caps separately counted;
no false telephoto acceptance.

Four independent actual fresh disposable XDG paths per tire:
stock no feature; positive explicit `--formation-lens-review`;
negative explicit both positive and no flag; comfort positive with
real preexisting Reduce Motion true ConfigFile loaded by PlayerSettings.
Env `FORMATION_LENS_QA_ISOLATED=1`, XDG path containing
`formation-lens-qa`, `FORMATION_LENS_QA_PROFILE=stock|positive|negative|comfort`,
`FORMATION_LENS_QA_TIRE=child_bike|ultra_mining_truck`, actual original
stage flags `--v04-world-preview --capture-mode --capture-stage=0`.
No source save/progress mutation. Each profile must use same actual
legal site, source authored mesh bounds and physical radius.
Independent comparator `python tools/formation_lens_review_qa.py
--stock <actual.json> --positive <actual.json> --negative <actual.json>
--comfort <actual.json> --out <report>` requires exact same camera
formation positions/orientation across all4, exact original camera
projection/lens negative and comfort, exact real source body/clock/score
and stored preferences unchanged. Actual positive focal ranges and
full actual frustum counts, not nominal target-only.

Next independent actual moving route test: genuine public child-tire
legal max13/aim0/Space, two actual C inputs for Formation; compare
actual physical source trace and terminal/save across stock/negative/
positive, all three manual modes leave old automatic slow motion
inactive as usual. Actual camera positions under matched fixed
optical update already covered by controlled fixture; separate moving
display cadence is not assumed exact. Native Forward+ real GPU/CPU
actual camera raster at small/giant near/portrait-safe/far/detail
representative poses is a separate visual quality test; no user GPU
claim from headless. Keep auto trackside GoPro unreachable branch
as distinct discussion, not part of this source.
