# Retained fragment physics: result / next launch lifecycle review

Independent source-only review based on public v0.4.3 / 6ec0c924. `--career-persistent-debris-physics-review` is default off; explicit `--no-career-persistent-debris-physics-review` wins. No new asset, workflow or dependency. This does not bundle the separate static fracture-direction candidate.

## Actual defect

A natural RESULTS freezes every loose fragment. Ordinary Continue keeps their bodies and the original retired target, but the next launch never reenables the retained bodies. This makes lightweight debris an immovable obstacle on future throws even when the real tire hits it. Unpausing previously unfroze every visible fragment without checking streamed physics terrain. Simply unfreezing all debris on READY could release off-map/unloaded bodies.

## Review change

For actual result-frozen finite bodies only, preserve their existing physical identities/poses, mass, collision layer/mask, exact solver translation/rotation velocities and sleeping flag as parking metadata. New fragments keep first-run behavior. A later actual live launch resumes managed bodies within 28 m of the tire only if their actual terrain physics tile is resident (or actual terrain surface exists for a nonstreamed region). Active managed bodies park again when their physics tile retires or beyond 42 m; the hysteresis avoids boundary churn and preserves last solver state. Park/resume is synchronous with the existing terrain-stream update. Record pose and validate it on resumption; do not write transforms, respawn, or synthesize velocities/impulses. If a body is no longer at the exact recorded pose, fail closed. Sleep state is restored, so an ordinary collision wakes sleeping bodies through Jolt.

RESULTS still freezes all result bodies; READY/replay preserves them; pause parks managed bodies without overwriting already parked state, resume only reenables eligible ones. Existing nonmanaged fragment pause behaviour stays in place. The original source target retirement, first score/unique hit logic, 144 fragment cap, per-body mass, shapes, friction, collision layers and career save are unchanged. This is locally paused/resumed off-camera physics, not a fully globally simulated world. No change to animal or other target logic. Live near-terrain and nonresident remote parking are proven below; a continuously moving tire crossing the 42 m/retired tile boundary during one uninterrupted throw and full native/Web replay/render acceptance remain to test.

Primary reference: [Godot RigidBody3D](https://docs.godotengine.org/en/4.8/classes/class_rigidbody3d.html) on freeze vs sleeping and collision wake. The existing game's `RegionalTerrainStream.fine` is the authoritative physical residency set.

## Actual public local QA, Godot 4.8 / Jolt

The harness follows the existing legal **programmatic UI handler flow**, not literal mouse input: universal hub Free Exploration card, Highland stage-selection metadata to avoid locally OOM switching two large maps, actual Atlas ground/collision checks and confirmation, visible aim/power inputs, ordinary SPACE release. No injected velocity/position after confirmed placement, score, hit callback, force, or impulse.

First run B1-SITE-75 Highland plain timber crate, 55.34 kg heavy truck, normal 10 m/s launch. Actual solver contact, eight physical fragments released (6 kg total), maximum movement 2.035 m, speed 5.444 m/s. All arms original score205/one unique first hit, same initial actual solver/fracture response, natural RESULTS froze all eight, ordinary Continue retained original retired crate and all eight same physical body identities. No career save change.

Second run legal Atlas placement with actual clear collision ray to retained original 0.75 kg fragment, same collision layer 8, normal 8 m/s launch. Actual solver `body_entered` contact with the same retained body, no duplicate score.

| Result | Unflagged and explicit negative | Flag active |
|---|---:|---:|
| Same body, finite mass and layer retained | Yes | Yes |
| Frozen in READY | Yes | Yes |
| Frozen throughout second live run | Yes | No (actual resident/near) |
| Measured motion after real second contact | 0.00000 m/s; 0.00000 m | Peak 1.69957 m/s; 0.04348 m |
| Body pose unchanged after contact | Yes | No |
| Old source retired, second score | Retired; 0 | Retired; 0 |

Active saves the exact corresponding parked pose; actual sleeping=true, linear/angular velocities zero before second release. Waking and rigid-body movement are the real solver's work. Actual normal P pause after second contact retains same pose/real solver velocities/spin/sleep, second P resume restores these exact state values without adding impulse or changing position. No synthetic movement.

Separate active remote arm uses actual legal Atlas ground roughly 1817.19 m away (not a synthetic position set), an ordinary live release, and actual original physics tile nonresident. All eight original body identities, saved motion and exact poses remain frozen/unchanged throughout the remote live launch; no fragment awakened over unloaded terrain.

Reproduction from godot/:
- `godot --headless --path . --fixed-fps 120 --script tests/career_persistent_debris_live_qa.gd -- --v04-world-preview --low-quality --career-persistent-debris-physics-review`
- Repeat with both positive and `--no-career-persistent-debris-physics-review`, then repeat unflagged.
- Active remote arm append `--persistent-debris-park-route`.

Observed final active 17/17, explicit negative 13/13, unflagged 13/13, separate active remote 12/12, all clean script logs. Native/Web actual GPU/frames, replay visual acceptance and continuous 42 m crossing test remain pending. No claim that all old fragments are globally simulated or that any render/photorealistic art has changed.
