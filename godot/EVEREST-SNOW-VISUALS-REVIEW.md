# Everest and Swiss visual snow contact refinement

## Scope and compatibility

Visual-only presentation: every actual snow slab is still the identical Jolt
rigid body, box shape, physical volume, mass, RNG for physical dimensions,
collision layers, launch impulse, friction, bounce, gravitational flow and
depletion. Replace its old stretched horizontal white capsule (a visible
coin/disc in actual footage) with four interlocking asymmetrically fractured,
textured visual pieces inside the same collision envelope. Independent visual
seed; no extra rigid bodies or kinetic energy. Existing real snow albedo and
normal textures add granular matte detail. Native plume count is bounded at
512 per emitter; Compatibility/Web retains the original authored particle
count rather than inheriting the denser desktop budget. Smaller soft powder
and irregular nonperiodic value noise replace periodic checkerboard sine
patterns in both avalanche spindrift and shared snow-contact powder shaders.
No tire deformation, scoring, terrain contact classification, collision mesh,
routes, camera time/focal/exposure controls or input changes.

## Verified actual engine evidence

- Native retake run 52130203362, exact source 2502075e4bde573949819a5d47d9d4e6a40a7d22,
  artifact 17984158928 SHA256 d2913e37721a3b746e35e7ac1daf9eb598020b0201e2261577bf7c8409dfbaf1.
  Headless actual Jolt visual-node snow regression 22/22 checks on original
  and candidate; all 124 actual avalanche release/flow telemetry records
  exactly equal. Geometry fixture: deterministic differently seeded
  mesh, 416 vertices, finite normalized normals, tangents and vertices
  bounded to unchanged collision envelope. Actual 150 consecutive game
  frames, real two slab releases (32 massed bodies), 42 actual solver
  powder emissions, and a real second airborne rebound. No smooth white
  capsule line in representative native frames.
- Native metered powder retake run 52134292737, exact 71163a6e32922d28c943ad9375ae92195f051568,
  artifact 17985954926 SHA256 8a93eb8e78360ede2c0b4f85c7d6371cf591b42d47ef6110586a31c76da34cfd.
  Real 150-frame 1280x720 H.264 sequence, 30 fps, 5 seconds; entire paired
  physical position, velocity, spin, scoring and snow slab state traces
  exactly unchanged. Periodic visible checker pattern removed from powder.
  Source ISO compensation, private formation focal settings and offline
  capture clock used for this staged media evidence are intentionally
  NOT part of this production visual branch.
- The clear, terrain-based 30 m DEM still does not provide submeter cliff
  fractures or photographic satellite color. Do not describe this limited
  visual improvement as a complete photorealistic Everest environment.

Run the new geometry test and existing actual physics regression:

```sh
godot --headless --path godot --script tests/everest_snow_slab_visual_qa.gd
godot --headless --path godot --fixed-fps 120 --script tests/everest_snow_qa.gd -- --visuals
```

The exact tested desktop visual code is retained except for the explicit
Compatibility/Web particle-count guard. Native Forward+ and headless real
Jolt fixtures passed in capture branch. Actual browser/Compatibility
appearance and Web performance still require the release gate; no verified
hardware GPU/FPS claim. This branch is reviewable and does not change the
release gate, game version, or public deployment.