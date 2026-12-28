# Retained fragment physics: v0.4.4 result / next launch lifecycle review

**Independent source-only review**, port/requalification of prior v0.4.3 branch `a4379acf11e441355d6589c4ee17f4f983a8e49b` onto exact formal parent `15a0b5ebff14b8da39f59de5697b0ecbb8f35e71` (`descent.gd` original blob `9a92af73ade86075c72f2dc5c386e30392e5372a`). This supersedes the older branch for integration; do not combine duplicate implementations. Flag `--career-persistent-debris-physics-review` default off; explicit `--no-career-persistent-debris-physics-review` wins. No new asset, workflow or dependency, no runtime settings/defaults changed. No wildlife or static fracture-direction candidate bundled.

## Actual defect reproduced on formal source
A natural RESULTS freezes every loose fragment. Ordinary Free Exploration Continue calls explore_ready/prepare and returns before ordinary career's unfreeze loop. Bodies and original retired target persist, but next live release never reenables the retained bodies. This makes lightweight debris an immovable obstacle even when the real tire hits it. Ordinary career Continue and pause-resume also previously unfroze visible debris without checking streamed physics terrain. Simply unfreezing all debris on READY could release off-map/unloaded bodies.

## Review change
For actual result-frozen finite bodies only, preserve their existing physical identities/poses, mass, collision layer/mask, exact solver translation/rotation velocities and sleeping flag as parking metadata. New fragments keep first-run behavior. A later actual live launch resumes managed bodies within 28m of the tire only if their actual terrain physics tile is resident (or actual terrain surface exists for a nonstreamed region). Active managed bodies park again when their physics tile retires or beyond42m; hysteresis avoids boundary churn and preserves last solver state. Park/resume is synchronous with the existing terrain-stream update. Record pose and validate it on resumption; do not write transforms, respawn, or synthesize velocities/impulses. If a body is no longer at the recorded pose, fail closed. Sleep state is restored, so an ordinary collision wakes sleeping bodies through Jolt.

RESULTS still freezes all result bodies; READY/replay preserves them; pause parks managed bodies without overwriting already parked state, resume only reenables eligible ones. Existing nonmanaged fragment pause behaviour stays in place. The v0.4.4 port additionally guards the ordinary career Continue loop: it no longer prematurely unfreezes managed bodies on READY, and already-parked metadata enforces freeze if an unexpected path would release it. Stock/negative and nonmanaged behavior unchanged. The original source target retirement, first score/unique hit logic, 144 fragment cap, per-body mass, shapes, friction, collision layers and career save unchanged. No added score callbacks. This is locally parked/resumed off-camera physics, not a fully globally simulated world. No change to animal or other target logic. Live near-terrain and nonresident remote parking are proven below; a continuously moving tire crossing the42m/retired tile boundary during one uninterrupted throw and full native/Web replay/render acceptance remain to test.

Reference: [Godot RigidBody3D](https://docs.godotengine.org/en/4.8/classes/class_rigidbody3d.html) on freeze vs sleeping and collision wake. The game's RegionalTerrainStream.fine is authoritative physics residency.

## Actual public local QA, Godot 4.8 / Jolt
The harness follows the existing legal **programmatic UI handler flow**, not literal mouse input: universal hub Free Exploration card, Highland stage-selection metadata to avoid locally OOM switching two large maps, actual Atlas ground/collision checks and confirmation, visible aim/power inputs, ordinary SPACE release. No injected velocity/position after confirmed placement, score, hit callback, force, or impulse. Each run uses isolated local profile directories; no save modification. Actual target contact settings not modified. Formal runtime original baseline executed before port.

First run B1-SITE-75 Highland plain timber crate, 55.34kg heavy truck, normal10m/s launch. Actual two tire solver normal manifolds439.224/267.719N·s, eight physical fragments released (6kg total), maximum movement2.035m, speed5.444m/s. Same exact initial actual solver/fracture response in all four controls and remote, original score205/one unique first hit. First fracture record SHA256 `0a9f49f810a177ffe04689afc73f8f9c4de0b55de4e7e0a59a432938c4433b68` for JSON after ACTUAL_CRATE_SPLIT marker without newline. Natural RESULTS froze all eight, ordinary Continue retained original retired crate and all eight same physical body identities. No career save change.

Second run legal Atlas placement with actual clear collision ray to retained original 0.75kg fragment, same collision layer8, normal8m/s launch. Actual solver body_entered contact with same retained body, no duplicate score.

| Result | Actual original formal, unflagged and explicit negative | Flag active |
|---|---:|---:|
| Same body, finite mass and layer retained | Yes | Yes |
| Frozen in READY | Yes | Yes |
| Frozen throughout second live run | Yes | No (actual resident/near) |
| Measured motion after real second contact | 0.00000m/s; 0.00000m | Peak1.69957m/s; 0.04348m |
| Body pose unchanged after contact | Yes | No |
| Old source retired, second score | Retired; 0 | Retired; 0 |

Active saves exact corresponding parked pose; actual sleeping=true, linear/angular velocities zero before second release. Waking and rigid-body movement are real solver's work. Actual normal P pause after second contact retains same pose/real solver velocities/spin/sleep, second P resume restores these exact state values without adding impulse or changing position. No synthetic movement. The new ordinary-career READY guard was directly assessed on actual retained physical fragments after legal exploration Continue: refuses unfreeze active, preserves stock allowance otherwise. **This is not a full normal career UI Continue test**; full actual career route remains to qualify.

Separate active remote arm uses actual legal remote Atlas ground roughly1817.19m away (not a synthetic position set), ordinary live release, and actual original physics tile nonresident. All eight original body identities, saved motion and exact poses remain frozen/unchanged throughout remote live launch; no fragment awakened over unloaded terrain.

Reproduction from godot/:
- `godot --headless --path . --fixed-fps 120 --script tests/career_persistent_debris_live_qa.gd -- --v04-world-preview --low-quality --career-persistent-debris-physics-review`
- Repeat with both positive and `--no-career-persistent-debris-physics-review`, then repeat unflagged.
- Active remote arm append `--persistent-debris-park-route`.
- Actual original source baseline run used original formal descent.gd with no flag before port (13 checks prior to added READY guard assertion).

Observed active18/18, explicit negative14/14, unflagged14/14, original formal13/13, remote13/13; clean logs. Exact raw contact/pose/first-split/second-contact/remote record strings with SHA256 in [QA evidence JSON](qa/v044_persistent_debris_evidence.json). Native/Web actual GPU/frames, replay visual acceptance and continuous42m crossing test remain pending. No claim that all old fragments are globally simulated or that any render/photorealistic art changed.

## Independent findings held for separate work
1. The same genuine first-impact formal trace still shows ordinary static crate release obtains post-rebound incoming (−1.330613,3.633914,.422756)m/s rather than real pre-solver approach (9.316702,−4.534544,.199409)m/s. Prior separate 6ec manifold direction review `8a2df26e1cc9eef6482a99d8793b78f7d61a958e` (see actual branch `godot/future-static-fracture-manifold-review`) addressed that issue. This port intentionally retains original first-impact direction and score exactly; do not confuse first-hit direction with second-contact persistence.
2. Strong wildlife hits use genuine coupled mass-based solve and articulated bone bodies, then persistent inert compound without standing recovery. Weak credited animal contact in current `_break_target` instead calls `startle_from_contact`, sets broken/recovered true, removes collision, and later allows ordinary grazing while visible. This is a separate suspected scored noncollidable-animal lifecycle gap, not fixed here; actual public weak-contact repro required before designing a narrow non-graphic response.
