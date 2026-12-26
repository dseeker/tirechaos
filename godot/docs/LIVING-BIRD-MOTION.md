# Living-world bird motion: continuous flight animation

This pass follows the motion-first principle in [Last Light's documented
workflow](https://github.com/mromidev/opus-5.6-workflow): fix actual movement and
verify the visual asset in-engine before introducing additional scenery.
Kimodo is a human/robot motion model, not an animal skeleton solution. Its
[upstream repository](https://github.com/nv-tlabs/kimodo) differentiates code
licensing from model checkpoints. No Kimodo, MetaHuman, Unreal, or third-party
runtime was installed or copied.

Tire Chaos already has a real, CC0 [Tevy Hooded Crow](https://tevy.dev/models/hooded-crow)
asset and imported glTF animation. See [asset provenance](../assets/ASSET-SOURCES.md).
This change retains that unmodified asset and all physical flight parameters.

## What was wrong

The previous glide slowed and contracted the *wrapped* fly-clip phase around
the extended-wing pose. A partial glide can cross the wrap's opposite branch cut,
jumping to a distant point in the clip even when the real elapsed time is only a
millisecond. The bird's visible banking was also unrelated to its horizontal
turning acceleration.

The new code samples the existing fly-clip phase normally and interpolates
actual Skeleton3D local translation, quaternion rotation and scale toward a
cached extended-wing pose. The source clip's matching endpoints remain
continuous; a full glide is a stable extended pose, low-frequency glide state
remains deterministic, and the fallback raptor's tip oscillation also relaxes.
The bird now banks into its actual ellipse turn according to signed lateral
acceleration with a bounded angle. This changes presentation only. The existing
flight coordinates, measured velocity, wing collision span, mass, hit scoring,
startle/flee trajectory and world height queries remain unchanged.

Replay snapshots now retain the actual sampled blend weight as well as clip
time; applying a snapshot invalidates the previous visual update tick. The
existing Compatibility visual cadence remains 15 Hz. No new textures, assets,
renderer effects, or external dependencies are included.

## Reproducible focused test

`godot --headless --path godot --script tests/bird_motion_qa.gd`

The test imports the actual 21-bone production rig and compares its real poses,
reproduces the former phase-cut sample, restores a replay snapshot, exercises
480 updates on a deterministic terrain height witness, and checks escape and
procedural raptor presentation. Initial isolated Godot 4.8 headless witness
passed 13/13, with:

| Witness | Previous | New |
| --- | ---: | ---: |
| Max local bone rotation jump across legacy phase cut (1 ms) | 1.11486 rad | 0.00276 rad |
| Max local bone rotation jump across true source loop (1 ms) | not measured | 0.00138 rad |
| Physical route max difference vs original analytic expression | - | 0 m |
| Physical velocity max difference vs original finite difference | - | 0.000000267 m/s |

The focused witness used byte-identical production bird and renderer profile
scripts, actual GLB asset and shader, and the unchanged LabArena material
factory extracted into an isolated fixture. It is not a full-stage playtest,
native GPU screenshot, browser test, or frame-rate claim. The actual
`bird_motion` test is registered in the complete gameplay QA runner for
integrated verification.

## Follow-up: distance-driven weak-contact animal gait

The next motion issue was the weak-contact avoidance animation. The existing
0.95-second startle displacement is authored from the animal's mass/impulse;
the path was correct, but playback rate still used the *pre-contact* grazing
velocity. Thus a previously stationary animal displaced its root through the
world while locomotion played at only one-quarter speed. It kept walking even
where the terrain/map guard actually prevented translation.

The startle branch now supplies the measured per-step root displacement to
the existing stride calibration as a separate visual parameter. It does not
rewrite the solver's `gait_velocity`, change positions, collision masks,
impulse, score, ragdoll logic, or the ordinary grazing path. A blocked step
advances the walk cycle by zero. The normal locomotion rate floor is unchanged.

`godot --headless --path godot --script tests/animal_startle_gait_qa.gd`
constructs the actual six licensed animal models and clips in an isolated
flat MountainWorld witness. A baseline run in the full game's imported
project failed 14 of 42 assertions; the matching candidate, dynamically loaded
against the same project dependencies and rigs (only the duplicate global
class registration omitted for this pre-merge witness), passed 42/42.

| Actual rig | Authored displacement | Prior sampled clip time | Fixed sampled clip time |
| --- | ---: | ---: | ---: |
| Cow | 0.697 m | 0.235 s | 1.161 s |
| Hare | 1.400 m | 0.235 s | 1.563 s |
| Pig | 0.820 m | 0.235 s | 1.316 s |
| Sheep | 0.943 m | 0.235 s | 1.443 s |
| Deer | 1.208 m | 0.235 s | 1.462 s |
| Fox | 1.400 m | 0.235 s | 1.540 s |

All seven witnesses (including blocked cow) had exactly zero analytic route
error. The blocked cow's 74 stationary frames previously advanced the
walk clock by 0.154 s; the fixed clock advanced by 0 s. The actual solver
gait velocity and cleared proxy state were unchanged. Both pre-merge
runs emitted the same existing 14-instance ObjectDB shutdown warning;
no new runtime or parser errors were observed. This is not a full-stage
impact retest, render comparison, or claim that animation is full foot-lock IK.
