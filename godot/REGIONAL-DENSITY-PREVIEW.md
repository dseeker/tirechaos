# Regional terrain density preview (opt-in)

This preview is **not** enabled by default. It targets the authored regional
streamer, not the Swiss or Everest survey DEM adapters. The default 2 m
collision grid, normal career progression and other game modes remain intact.

## Run

From `godot/`, using Godot 4.8:

```sh
godot --path . -- --dolomite-radial --regional-dense-terrain
```

The Dolomite prototype unlocks normally through career progression. With the
existing `--irish-scale` flag, the same density option works on Irish regional
terrain. No tire speed, scoring or physical rest rule is changed.

## Geometry and streaming

- `RegionalTerrainScale.fine_spacing_m` defaults to 2. `enable_dense_geometry()`
  explicitly selects 1 m and initializes deterministic authored microrelief.
  The relief vanishes near the launch crown and grows gradually; it is not
  fabricated higher-resolution survey data.
- The near visual mesh and Jolt `HeightMapShape3D` share exact float32 height
  posts and triangle diagonal. `collision_height` uses that same spacing.
- Instead of nine dense tiles, the active set contains the current 160 m tile,
  its nearest three adjacent tiles, and velocity-predicted tiles up to six
  total. A 1 m tile has 161 x 161 posts and 51,200 equivalent grid triangles.
  Physics activation always completes before existing tiles retire.
- The pure-data worker builds immutable vertex/normal/tangent/height arrays.
  Scene attachment, mesh upload and collision shape creation stay on main.
  Cache holds at most eight ready arrays, prioritizing seats ahead of actual
  tire velocity; missing data synchronously falls back to preserve collision.
- The middle visual tier selects local tiles using projected coarse-segment
  size. One middle upload per rendered frame avoids rebuilding a full ring
  in a single physics tick. Far and intermediate visual-only skirts guard
  visible cracks between differently sampled tile edges; they never become
  collision faces. This is a staged LOD transition, not full geomorphing.
- Web does not use worker threads. Keep the existing default grid until actual
  hardware/browser performance and gameplay gates are measured.

Godot recommends the regular-grid
[HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html)
for terrain collision and documents the constraints on
[thread-safe resource preparation](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html).

## Verification

```sh
godot --headless --path . --script res://tests/regional_density_qa.gd
godot --headless --path . --fixed-fps 120 \
  --script res://tests/regional_density_natural_qa.gd -- \
  --capture-mode --low-quality --dolomite-radial --regional-dense-terrain
```

171/171 real Jolt geometry/post/seam checks passed across radial Dolomite,
Highland and Irish. The exact final prefetch implementation repeated the
ordinary northward motorcycle launch, with staged prior-stage eligibility only:
2,426.999 m traveled in 240.358 s, real valley reached, one unique physical hit
and 955 points, then 2.008 s supported rest at zero linear/rim speed. Four tiles
(204,800 grid triangles), eight arrays, 34 ready cache hits, no thread joins
while activating a needed tile; the four initial tiles were synchronous.
Worst ready activation was 11.64 ms in the headless cloud run, not a GPU FPS
claim. The full Dolomite score/hit gate requires separate career-route QA.

`tests/regional_density_native_qa.gd` captures the actual world mesh from a
staged matching camera in native rendering, including wireframe. The earlier
HeightMap revision produced genuine 960 x 540 OpenGL software compatibility
wireframes: baseline 2 m/115,200 live grid triangles vs preview 1 m/204,800.
The software normal-shaded fixture was overexposed, so it is not presented as a
photorealistic screenshot. Final progressive middle-upload scheduling and
Forward+ hardware visual performance remain to be verified on Dan's GPU.
