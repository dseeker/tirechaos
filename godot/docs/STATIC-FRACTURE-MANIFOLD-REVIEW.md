# Static proxy fracture direction: actual public collision review

Source-only independent candidate from released v0.4.3 / 6ec0c924. `--career-static-fracture-manifold-review` is default off; explicit `--no-career-static-fracture-manifold-review` wins. No imported assets or dependencies.

## Actual defect and correction

A direct ordinary static destructible proxy has already rebounded under Jolt before the deferred finite fragment callback. Previously the callback read the overwritten global pre-contact direction/speed from the next tick, which can point backward/upward even though the tire arrived fast downhill. That is a wrong release direction, not a mistake in Jolt's legitimate static rebound.

Use the real strongest qualifying recent target-specific manifold in the existing tire's read-only physics integration callback (previous actual sampled linear velocity, outward contact normal, exact contact point, normal impulse and solver-after velocity). Retain only closing contact, current target ID, three physics-frame expiry. No solver force or impulse is added. Direct static prop finite release consumes the measured pre-solver approach and exact contact normal if present. No-contact/stale inputs take the old path unchanged. Existing analytical aggregate finite-mass response is applied once instead of the temporary infinite-mass proxy response; it does not add the raw proxy impulse on top. Recorded proxy rebound remains unchanged as a witness. Existing yield gate, first target ID, score, particle implementation, count/masses, parked/static/moving prop routing, wildlife, light carton and companion/debris source paths remain separate. This remains a finite translational fracture approximation, not FEM or a complete simultaneous multi-contact solver. The source does not claim changes to threshold accuracy, fracture geometry, all materials or future GPU visuals.

Primary engine reference: [Godot PhysicsDirectBodyState3D](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectbodystate3d.html) and [RigidBody3D](https://docs.godotengine.org/en/4.8/classes/class_rigidbody3d.html). Existing shared Godot physics conventions used; no plugin download.

## Reproduction on actual public game

Godot 4.8 / Jolt, headless fixed 120 Hz, Free Exploration mode via universal hub and existing stage metadata to load Highland directly (avoids local memory exhaustion transitioning between two large maps). The ordinary Atlas selection confirmed actual ground, normal UI aim/power and SPACE; no injected tire position/velocity after confirmation, score, hit callback or impulse. Heavy truck 55.34 kg, ordinary power 10 m/s; target B1-SITE-75. Raw solver manifold identical across arms: frame 27 incoming (9.316702, -4.534544, 0.199409) m/s; frame 28 two normal impulses 439.2245/267.7193 Ns at (624.9446,322.8622,13.29069)/(624.9446,322.8622,13.57269). Raw rebound (-1.330613,3.633914,0.422756) m/s.

| Quantity | Legacy / explicit negative | Flag active |
|---|---:|---:|
| Fracture response input | post-rebound (-1.331,+3.634,+0.423) m/s | measured (9.317,-4.535,+0.199) m/s |
| Aggregate finite impulse | (-8.787,+23.998,+2.792) N·s | (+64.336,-21.567,~0) N·s |
| Actual approach dot finite impulse | -190.134 | +697.198 |
| Translational energy before/after | 419.327→388.883 J (wrong initial witness) | 2971.835→2759.747 J |
| Momentum residual | 0.00000786 N·s | 0.00001538 N·s |
| Actual fragment count / mass | 8 / 6 kg | 8 / 6 kg |
| First 65 ticks max body displacement | 1.606 m | 2.608 m |
| First 65 ticks max body speed | 4.630 m/s | 12.692 m/s |
| First score / unique hits | 205 / 1 | 205 / 1 |

The actual solver's static rebound remains present in both witness traces. The positive response uses the exact observed approach, not the user-selected launch slider after the dynamics; approach-input difference 0.0 m/s vs legacy 13.42 m/s. Both input/output energy and momentum budgets are explicit. Existing threshold/score logic intentionally unchanged; future work may independently audit its own precontact evidence.

Run from godot/:
- `godot --headless --path . --fixed-fps 120 --script tests/public_crate_actual_audit.gd -- --v04-world-preview --low-quality --fracture-direction-only --career-static-fracture-manifold-review`
- Repeat with both positive and `--no-career-static-fracture-manifold-review`, then repeat unflagged.
- No-contact and expired actual witness input are verified to leave exact legacy approach/normal unchanged. The non-direction-only case also provides baseline same-fragment second-contact diagnosis, not a persistence fix.

Observed active, explicit-negative and unflagged 12/12 each, all clean logs, actual matched score and manifold; native and Web render/gameplay gates pending.

## Related baseline physics audit, not changed here

Prior public base tests teleported/preassigned tire velocity, so we separately ran ordinary public Atlas launches. The read-only audit harness `tests/public_wildlife_actual_audit.gd` runs the Irish public hub/mode, legal placement/aim/power, actual Jolt contact and natural result, without injecting motion or score. Default is sheep; append `--cow` for cow. Both real published-base arms passed 10/10. Sheep B0-SITE-94, 62 kg, ordinary heavy-truck 10 m/s: raw proxy impulse 654.037 Ns; finite paired impulse (367.513,-89.018,-152.229) Ns, actual 21 bone bodies/20 joints, COM horizontal travel 2.855 m, root travel 2.928 m, projected travel 2.983 m, actual terrain contact, camera movement 11.67 m. Cow B0-SITE-77, 680 kg: raw proxy impulse 661.086 Ns, finite (645.077,-153.157,255.404) Ns, COM travel 0.643 m, root 0.921 m, 21 bodies/20 joints and camera motion 18.052 m. Natural RESULTS and normal Continue retain the same 21-hull persistent downed body per actual run. The animal is temporarily static until solver contact, then finite paired response/rigid ragdoll; not an initially dynamically simulated standing actor. These cases prove strong non-graphic body displacement (not just in-place drop), not every mass/angle or visual review.

Legacy Highland crate B1-SITE-75 same legal launch natural results: actual eight fragments displaced up to 2.035 m; all eight bodies retained but all froze on RESULTS and remained frozen after Continue. A second legal Atlas placement and ordinary 8 m/s launch hit the same finite 0.75 kg fragment via actual solver body_entered: it stayed frozen and its pose/displacement remained exactly unchanged, zero score. Independent persistent-debris resume candidate needed; not bundled with direction correction.
