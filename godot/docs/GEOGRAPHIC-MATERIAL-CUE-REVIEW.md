# Geographic target material cue review (default off)

Independent source candidate against released v0.4.3 commit
`6ec0c924093cedbd232500f708386eab801c0448`. Enable with
`--geographic-material-cue-review`; explicit
`--no-geographic-material-cue-review` wins. No new audio assets, music,
mixing changes, collisions, geometry, damage, scoring, telemetry schema or
progression changes. Neither flag is currently in the public feature menu.

## Why
The existing Swiss/Everest foley used category only: crates wood and every
other target stone. Thus a Swiss resort barrel (still an authored red box
placeholder, not a round model) sounded like stone, and a crate-category
Everest oxygen-rack metal component sounded like wood. The existing regional
component recipes already carry explicit material roles.

Copy only explicit wood, metal or stone roles onto the owning CollisionShape3D.
Use the actual Jolt contacting collider shape index (not nearest mesh or body
name), resolve ownership immediately, and retain the role with the existing
strongest pending hit. Route only after the existing CareerHitLedger accepts
the unique hit. Unsupported, absent or invalid roles/index keep original
category fallback; no guesses for fabric, ice, paint, composites or whimsical
paths. Swiss's explicit primitive rock/wood crate/resort metal barrel roles
are authored at construction, not inferred from color. Everest's magnetic
mastery crate is documented steel and receives that role; ordinary regional
compound parts are individually tagged. Optional scanned stones and whimsical
recipes are unchanged and use the existing fallback.

Godot references: [PhysicsDirectBodyState3D](https://docs.godotengine.org/en/stable/classes/class_physicsdirectbodystate3d.html),
[CollisionObject3D shape ownership](https://docs.godotengine.org/en/stable/classes/class_collisionobject3d.html),
[AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html).
Reuse the existing licensed samples and matching two-layer sound bank in
DescentAudio. Their original gain, pitch, position, buses, voice limits and
mute behavior are unchanged. No listening is asserted by headless counters.

## Actual compact Jolt proof
Run from the Godot directory:
```sh
godot --headless --path . --script res://tests/geographic_material_cue_qa.gd -- --geographic-material-cue-review
godot --headless --path . --script res://tests/geographic_material_cue_qa.gd -- --geographic-material-cue-review --no-geographic-material-cue-review
godot --headless --path . --script res://tests/geographic_material_cue_qa.gd
```
All three arms: 25 assertions, zero failures, no errors/warnings. Actual
production Swiss/Everest target field _spawn constructs finite bodies with
production geometry and mass. Fixture relocates whole assembly in isolated
level gravity-free Jolt space and launches mini-car tire once at 9m/s to
make deterministic contacts; production stage _solver_target_contact and
_apply_target_hits accept the actual manifold via real ledger, not injected
hit calls. This is not a public full-map run or a visual/audio audition.

| Contact | active | default / explicit negative | measured impulse Ns | points | peak target m/s |
|---|---|---|---:|---:|---:|
| Swiss crate | wood | wood | 26.3521385 | 440 | 3.366938 |
| Swiss resort barrel | metal | stone | 26.3521385 | 440 | 3.366938 |
| Swiss rock | stone | stone | 47.1764450 | 420 | 3.369746 |
| Everest oxygen rack (actual metal component) | metal | wood | 41.9653053 | 350 | 1.090353 |
| Everest expedition duffel (unclassified component) | fallback wood | wood | 36.4561577 | 350 | 1.660796 |

Each case: one accepted ledger hit, two existing cues, once-only ID retirement,
unchanged base point count, actual finite body displacement, invalid index
fallback. Negative/default full records match exactly. Strip only role and cue
from the five JSON contact records, serialize with Python json.dumps(sort_keys=True):
all three SHA256 are
`c59720857eaf54b313f348e06f3809bdfc11bcc7b8dd23d9f2ab2fdb4aaff133`.
Identical measured impulse, incoming, hit point, target/tire position and
velocity, peak, points, manifolds and audio event count.

Pending before activation: actual streamed geographic route with ordinary
player controls, physical GPU and Web listening with matched impact footage,
and normal/mixed component audition. Swiss barrel's box geometry is a separate
physical/art issue: existing repo already sources Poly Haven Barrel 03 CC0
(`assets/models/barrel.glb` in ASSET-SOURCES), and an authentic curved mesh
plus conservative matching cylinder/convex collider should be separately
flagged and validated. No change to that geometry in this candidate.
