# Finite movable ordinary crates and steel drums (WIP)

Exact baseline 80ef221. Launch normal next-gen career with
`-- --career-moving-props` (plus existing normal stage selection). Off by
default. All ordinary (non-catalog, non-light-carton) wooden crates and steel
drums now have finite rigid Jolt bodies before contacting the tire. Existing
light carton, wildlife, stone and assembled regional catalog systems are
unchanged. Catalog equipment still uses its existing finite-fragment release
and resisted-hit mechanism; extending it to a pre-contact movable assembly
requires separate per-object center-of-mass/hull validation.

- Empty steel drum 19 kg, low restitution, real cylindrical Jolt envelope.
  Actual manifold impulse and sampled pre-impact relative translational
  energy govern persistent inward visual dent depth/width and rolled edge.
  Native 64×32 indexed shell rings, UVs/normals/tangents regenerate; existing
  scanned metal material reused. No extra impulse, demolition or shattering.
  Max five persistent deform zones, bounded 28% radius, end rims protected.
  **Visual plastic deformation only**: fixed rigid cylinder collision remains
  conservative; not a soft-body finite-element steel simulation and not
  geometrically exact after dent. Native asset/lighting captures pending.
- Ordinary 12 kg timber crate first physically moves under real solver
  contact. Strong impacts with both design seam thresholds met (9 Ns and
  24 J estimated relative translational energy) fracture six actual mass-
  partitioned panels at the actual pose, using each panel velocity
  `v + omega × r` and inherited angular velocity. No scripted energy addition
  or teleport launch. Collision hull remains rigid box pre-fracture.
- Actual callback uses existing unique career target ledger; repeat dent
  or later fracture can still occur, but not another score. Region bodies
  park/freeze until real nearby fine collider tiles load; retire on fracture.
  Replay records body transforms; visual dent history is not yet temporally
  rewound. No change to stable/default progression or score.
- Relative energy is an estimated available reduced-mass translational
  energy from sampled pre-contact velocity, not measured plastic fracture
  work; measured Jolt impulse is reported separately. Explicitly bounded
  by actual incoming test energy, never used to boost actual body motion.

## Actual controlled solver results

Godot 4.8 headless `--path godot --script tests/career_movable_prop_qa.gd`
passed 9/9 with no errors and integrated descent compiled in project context.
The fixtures use actual CareerTireArt physical radii/width/mass and career
ring inertia, Jolt cylinder and genuine collisions, one initial velocity
set, no injected contact or score. Zero-gravity isolated test to compare
momentum transfer, not natural downhill travel (distances are laboratory
displacement, not typical game distances). Existing real unique-hit ledger
tested using measured impulse; no full scored route claimed.

| Actual striker | Impact | Impulse Ns | Body speed m/s | Result |
|---|---|---:|---:|---|
| 0.36 kg child bicycle, 13 m/s | crate | 4.387 | .429 | .481 m displacement, intact |
| 0.36 kg child bicycle, 13 m/s | steel drum | 5.036 | .265 | .296 m displacement, .05493 m visual dent, intact |
| 55.34 kg heavy truck, 10 m/s | crate | 69.003 | 10.141 | six moving panels, 12 kg total, momentum error 1.49e-8 Ns, inherited energy 677.57832→677.57829 J |
| 55.34 kg heavy truck, 10 m/s | steel drum | 168.525 | 8.870 | 11.506 m displacement, .1176 m bounded visual dent, intact |

Actual before/after vertex arrays differ for both barrel collisions.
Absolute finite material thresholds are tunable game design, not measured
steel/wood fracture curves. Retain the former full career QA and run a real
legal route with this opt-in next, including streamed parking, scores and
native visual review, before promotion.

Godot 4.8 supports Jolt SoftBody3D, especially elastic/cloth deformation, but
a plastic steel barrel with permanent localized yield and bounded real
momentum needs independent tested material simulation before claiming true
soft-body metal. See official [SoftBody3D](https://docs.godotengine.org/en/4.8/classes/class_softbody3d.html),
[soft body tutorial](https://docs.godotengine.org/en/4.8/tutorials/physics/soft_body.html)
and [PhysicsDirectBodyState3D](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectbodystate3d.html).
