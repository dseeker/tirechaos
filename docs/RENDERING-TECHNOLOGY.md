# Rendering technology research and adoption plan

**Date:** 25 December 2026. **Target:** Tire Chaos post-v0.3, Godot 4.8 desktop-first. Owner-approved direct integration track; implementation occurs in parallel development branches, not as a separate evaluation-only phase. Status and evidence distinguish implemented from pending. See [release milestones](../ROADMAP.md) and [AAA review](../godot/AAA-QUALITY-ROADMAP.md).

## Decision: improve real art and geometry first

Godot is capable of a much stronger outdoor look. A high-end result depends on coherent topography, texture scale, object models, believable lighting, stable temporal imagery and measured GPU budgets. A lens filter will not make a visibly low-poly mountain into a realistic mountain. Likewise, adding more polygons to an interpolated elevation grid only smooths that grid; it does not add surveyed real-world detail.

Separate three layers:
1. **Macro relief:** source DEM or explicitly authored geology. Terrain heights, collider rays, route progress and target placement agree.
2. **Meso relief:** locally dense physical terrain, embedded scan-based rocks and weathered features. Stream matching geometry/collision around actual tires. Use smooth shared normals and distance-dependent LOD with seam checks.
3. **Micro relief:** photographed height, normal, roughness and albedo maps; slope-corrected triplanar or projected samples, anti-tiling and distance fades. Optionally real camera-local visual displacement or parallax with small amplitude, explicitly not a change to the tire's collision floor.

## Approved integration workstreams

| Tool | Decision | Rationale / risk |
| --- | --- | --- |
| [Terrain3D 1.1](https://github.com/TokisanGames/Terrain3D) (MIT) | **Integrate in v0.4 development build** | C++ GDExtension with GPU clipmaps, terrain/foliage LOD, terrain authoring, texture blending and new height texture displacement. [Displacement](https://terrain3d.readthedocs.io/en/stable/docs/displacement.html) adds camera-local mesh density but can deviate from collision; small tire contact must be meaningful. [Platforms](https://terrain3d.readthedocs.io/en/stable/docs/platforms.html): desktop supported, Web experimental, Metal support not fully clear and macOS binaries need proper signing for distribution. Keep existing native GDScript terrain and Web fallback. |
| [ProtonScatter](https://github.com/HungryProton/scatter) (MIT code) | Integrate as forest/meadow authoring tool | Rules for natural vegetation and rock placement, projection onto geometry. Separate editor-time layout from authoritative runtime fixed/rigid collisions. Do not blanket dense foliage or import demo content without checking asset-specific permissions. |
| [Spatial Gardener](https://github.com/dreadpon/godot_spatial_gardener) | Alternative only | Arbitrary-surface foliage painting; best tuned for finite scenes. Compare against native instancing and Terrain3D instancer before adding overlapping systems. |
| [Volumetric cloud demo](https://github.com/clayjohn/godot-volumetric-cloud-demo-v2) | Desktop atmosphere reference/pilot | Physically motivated sky/atmosphere and cloud raymarch using compute shaders; Forward+/Mobile backend, not Web. Benchmark time, cloud temporal stability, exposure and altitude variation; only adopt license-compatible code/assets. |
| [Poly Haven](https://polyhaven.com/license), [ambientCG](https://ambientcg.com/) | Continue selective use | CC0 photographed PBR surfaces, models and HDRI. Match world texel density, physical roughness, original scan scale. Keep provenance list. Download appropriate resolution/geometry, not maximum file size by default. |
| [Voxel Tools](https://github.com/Zylann/godot_voxel) | Integrate localized v0.6 terrain | Chunked smooth voxel meshes support arbitrary surfaces and terrain editing. Could be useful for specific overhangs or localized deformation; full mountain conversion introduces new streaming, memory and collision complexity. Keep the heightfield for general slopes. |
| [RenderDoc](https://github.com/baldurk/renderdoc) + [Godot Visual Profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html) | Adopt for measurement | Native frame capture can inspect shader/mesh/shadow and rendered primitives; Godot profiler divides CPU and GPU cost. Software GL tests are useful functional/art checks, never hardware FPS claims. |
| Ocean FFT plug-ins | Do not add now | Swiss ponds are shallow inland crossing features, not ocean surface simulations. Keep existing proven water buoyancy/drag/skip and improve localized shore foam, spray and reflections. |

## Native rendering quality plan (no new dependency needed)

- **Lighting:** physically calibrated sun/sky/HDRI and exposure; use [physical units](https://docs.godotengine.org/en/stable/tutorials/3d/physical_light_and_camera_units.html) and consistent white balance/sky across snow, rock and grass. Expose tonemapping and exposure for controlled comparisons.
- **Forward+ desktop:** investigate SDFGI/SSIL/SSAO, reflection probes and SSR judiciously ([post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html), [SDFGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html)). Screen-space effects miss off-screen information and SDFGI has movement/streaming limitations. Do not enable every option globally.
- **Shadow and anti-aliasing:** benchmark TAA vs FSR2 at native resolution, MSAA and anisotropic mip sampling; treat grass alpha and specular roughness limiting separately ([AA docs](https://docs.godotengine.org/en/4.5/tutorials/3d/3d_antialiasing.html)). Recheck actual previous player flicker complaint in motion.
- **Large world:** [HLOD visibility ranges](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) for villages and distant vegetation, MultiMesh per spatial cell, lower-cost far materials and stable fades. Cull under hills/buildings only where meaningful; open terrain gets more from LOD than blanket occlusion.
- **Cinema:** retain our tested manual, formation, cinematic impact and replay systems. Keep physical 50/80mm closeups with appropriate focal depth, wide environment focus and subtle optics. No heavy filters to mask poor art.
- **Compatibility:** [renderer comparison](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html); separate desktop Forward+ from lighter Compatibility Web. Preserve actual gameplay and maintain clear visual fallback.

## Terrain3D integration: before/after and acceptance criteria

1. Pin a specific official release compatible with our Godot binary, validate hashes/package contents and licenses; integrate into an isolated game development branch immediately. Keep shipping branch stable until tests pass.
2. Same actual Swiss DEM / Irish slice, reference material, camera, light and trajectory for both existing mesh and plugin. Compare displacement off/on, vertex density, near vs far and silhouette, geometry detail and tile/collider error. Document true source resolution vs authored detail.
3. Use Jolt actual terrain rays and several natural small/large tire launches, same controls and score semantics. Ensure no hidden rocks, seam jumps, visual mismatch large relative to a 0.415m child tire, score loss or delayed collision loading. If decorative displacement differs from physical floor, keep it millimeter-scale and labeled.
4. Actual native same-pose stills, rolling footage, CPU/GPU frame time, draw calls, triangle count, VRAM and peak live collision chunks. Same settings and device. Avoid claiming GPU performance for software render captures.
5. Native Win/Linux/macOS ARM64 packaging, Web on separate low-risk pipeline. Continue current GDScript terrain if Terrain3D does not clearly win measured realism/performance or creates export and physics risks.
6. Implement now; compare real before/after and use reproducible native and browser tests before publishing. No separate owner approval prerequisite for integrating the development build. No blanket plugin conversion and no delay to v0.3 bug fixes.

Parallel now: terrain and shared collision density, deterministic vegetation, physically motivated atmosphere, volcanic relief and effects, localized voxel terrain, and release integration/profiling. Expand across all stages, capturing matched actual frames and preserving browser fallback.

