# Isolated actual mesh-proxy camera and optics diagnostic

Held-only follow-up to exact real source recording bbb057510e96ecf84aa535dd5a52d0d4eac5f106.
Prior actual 17/17 recording witness SHA-256
`c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214`,
241 contiguous genuine active source snapshots from real direct solver
frame73, prior actual anchor position residual 15.258789µm, basis1.1934e−7.
The prior comfort-only whole-route and normal-cinematic full-route RED
remain unchanged. This test never launches a live source run and does
not qualify full live slow motion, full terrain raster, camera handoff,
GPU performance or release.

## Run only on exact source and independently verified raw

Actual fixture `godot/tests/career_piano_time_lens_proxy_qa.gd` on
the original authored Irish exploration stage with the original
source assets, same arm2 actual map setup/monster tire selection,
real disposable existing Reduce Motion ConfigFile loaded through PlayerSettings.
Requires `--career-piano-time-lens-proxy`, existing explicit
`--career-intact-piano-review`, `--v04-world-preview --whimsical-targets
--capture-mode --capture-stage=0 --piano-route-arm=2`.
Environment `CAREER_PIANO_TIME_LENS_PROXY_ISOLATED=1`,
XDG data directory contains `career-piano-time-lens-proxy-qa`,
`CAREER_PIANO_TIME_LENS_ACTUAL_RECORD` points to exact verified
prior witness. The source loader matches mesh arrays, original
30 collision boxes, local transforms and original mesh/shader source
fingerprints to prior actual recorded bytes, leaves live tire/body
frozen in READY, and never presses actual launch. The final source
snapshot must match the initial relevant source frame, body poses,
velocities, camera optics, settings, progress, score and geometry
without touching Engine.time_scale or source body transforms.

Three separate actual `SubViewport` instances each own separate
`World3D`. MeshInstance3D proxies use the exact same actual source
mesh objects read-only, with independent duplicated material instances
and original local transforms. Proxy transforms alone follow actual
captured source rows via Godot Transform3D.interpolate_with at analytic
indices. No substitute shapes or source gameplay writes. No source
material/mesh/terrain changes. Engine camera actual `ImpactCinematic`
begin/pose/step_clock and `CinematicLens` physical optical state run
on isolated cameras with duplicated source CameraAttributesPhysical.
The actual initial recorded FOV is known, but prior raw did not record
initial live lens aperture/focus state; diagnostic seed explicitly
uses source READY exposure and actual subject depth. The actual
source height query is read-only. No moving source world's collision
queries, no static terrain mesh or true source full-scene lighting in
proxy world. Polar handoff and original career ImpactFrame.fit are not
qualified in this first isolated optics proof. Frustum counts are
recorded honestly, not used as a broad camera acceptance gate.
Original material resource identity is preserved read-only, but dynamic
historical tire shader/deformation/uniforms, atmospheric scenery and
effects are not replayed. SubViewport UPDATE_DISABLED; actual Camera3D
projection and lens properties are computed, no raster or physical
GPU/display claim.

The three nominal30,60,120Hz presentation schedules consume identical
481 fixed120 internal camera/optical updates. They are grouping tests,
not measured actual displayed frame rates. Actual proxy poses,
camera pose/fov/projection, physical lens focal length/focus/aperture/
EV and director/frustum observations are required exact at common
timestamps. Analytical four-second curve maps final source time
194.82 ticks; sample194→195 weight.82. Actual source geometry and
source save remain untouched.

Independent verifier:
`python tools/career_piano_time_lens_proxy_qa.py <exact-source-record>
<actual-proxy-witness> <actual-report.json>`. It validates original
source SHA, actual mesh/camera identity and geometry, actual 481
director steps for each schedule, exact common outputs, real projection
finiteness, physical lens FOV and EV preservation, actual raw frustum
counts, exact analytic source index/weights. Actual results may be
RED; keep them. Source-only test does not change production camera
or clock. Do not equate exact camera geometry with image quality.

Next: if isolated optical proof passes, a separately bounded true
rendered visual diagnostic may add exact source terrain mesh/material
and real directional/environment resources to the separate viewport;
actual matched source collision/occlusion proxies are required before
original camera handoff safety. Full live presentation ownership and
timeline catch-up remain distinct design problems.
