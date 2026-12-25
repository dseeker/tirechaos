# Native desktop image quality and stable meadow shadows

## Why the first GPU playtest flickered

The prior meadow divided the grass into 12 m cells and reevaluated their hardware shadow-casting state every 0.4 seconds. When the tire crossed a 14 m cell-center threshold, whole clumps of animated geometry abruptly gained or lost shadows, even during chase footage. This is a concrete implementation cause, not a graphics-driver diagnosis. The 2K atlas imports for the grass also had mipmaps disabled, and default antialiasing was 4× MSAA alone. MSAA helps geometry silhouettes, but does not stop texture, specular or shader-induced temporal aliasing.

## What changed (native Forward+ only)

- Permanently omit dense individual grass blades from the directional shadow maps. Terrain PBR AO, per-blade base occlusion and real directional shadows from trees, tire, props and terrain remain. Grass stays fully opaque geometric ribbons, not alpha cards. Continuous distance-based geometry flattening replaces stochastic dither fade, and the per-cell visibility range ends after the geometry has flattened. Wind still moves grass and tire contact still bends it, with more restrained high-frequency motion.
- Two small mipmapped, edge-padded textures derived from the existing CC0 Poly Haven grass scan retain the actual leaf color and normal grain without sampling black atlas background. Actual geometry defines the blades' silhouettes; alpha-to-coverage is not useful for these opaque meshes. For future cutout vegetation, use alpha scissor/coverage with matching mipmaps instead of blended transparency. Native turf and foliage color and transmission are moderated, and AO is less harsh. Physical HDR sun and camera exposure remain unchanged rather than using a blanket saturation/exposure filter.
- The directional shadow atlas and soft filter scale with the quality preset. PSSM keeps all four splits and blends them, concentrating coverage in the camera's near field (96 m High; 110 m Ultra vs the former 145 m). Real shadows remain on the sun. Native screen-space contact shadows are explicitly opt-in: they can see grass even when its hardware shadow casting is off, and can introduce a distinct screen-space flicker. The new setting allows controlled before/after comparison while preserving real shadows and AO. Contact shadow blur is softened when enabled.
- New native defaults: High, native render scale, TAA + 2× MSAA, 16× anisotropic filtering, high shadow filtering. Project defaults and persisted profile application agree. Ultra enables 4× MSAA, 8192 shadow atlas, ultra filtering and up to 115% render scale (capped to native near 4K). Balanced 90%/TAA and Performance 75%/SMAA are provided. The web edition retains its separate previous Compatibility profiles/shader/lighting; no physical simulation or scores change.

## Playtest instructions

F12 opens settings. Select High first, then compare Ultra on a known route (it has a substantial memory/performance cost). Test the same launch on the same level with the optional contact-shadow switch OFF and then ON. F7 saves the actual rendered frame and a JSON report, including actual viewport AA state, render scale, requested shadow preset, live directional cascade values, contact-shadow state and hardware grass-caster count. Send both PNG+JSON from each variant along with any brief screen recording of remaining fade/shimmer; a still cannot establish flicker frequency. Use F11 fullscreen for the monitor's native output if desired. F7 is native-only and never fabricated in a headless run.

## Primary technical guidance

- [Godot 4.8 3D lights and shadows](https://docs.godotengine.org/en/4.8/tutorials/3d/lights_and_shadows.html): directional split ranges, quality, soften and contact-shadow behavior.
- [Godot 4.8 3D antialiasing](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_antialiasing.html): TAA for shader/temporal aliasing, optional combined MSAA, alpha-to-coverage on actual cutout materials.
- [Godot 4.8 resolution scaling](https://docs.godotengine.org/en/4.8/tutorials/3d/resolution_scaling.html): native resolution, supersampling, temporal anti-aliasing and memory cost.
- [Godot 4.8 image import](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_images.html): mipmaps and proper normal maps.
- [Godot 4.8 ProjectSettings](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html) and [DirectionalLight3D](https://docs.godotengine.org/en/4.8/classes/class_directionallight3d.html): contact-shadow visibility, project settings and cascade controls.

This pass verifies real scene, setting, material/import, and geometry state using Godot 4.8. Headless checks cannot certify GPU visuals, temporal artifacts or frame rate: acceptance remains the real Windows GPU's High/Ultra and contact-shadow A/B captures. It does not claim that removing the deterministic shadow-cell pop by itself achieves final photorealism.


## Controlled native rendering evidence

`tests/desktop_shadow_ab_views.gd` captures the actual Irish Meadows terrain and vegetation, not a mockup. On a constrained software Vulkan display, run old and new states in separate processes to avoid retaining two sets of pipeline allocations. For example, with a working graphical display and Vulkan ICD:

```bash
godot --path godot --rendering-method forward_plus --resolution 480x270 --script res://tests/desktop_shadow_ab_views.gd -- --terrain-only --capture-dir=/tmp/old
# If the first process cannot finish with TAA, its first two frames are the old state.
godot --path godot --rendering-method forward_plus --resolution 480x270 --script res://tests/desktop_shadow_ab_views.gd -- --terrain-only --new-only --no-taa --capture-dir=/tmp/new
```

Four genuine 480×270 frames were captured using Godot 4.8 Forward+ on Mesa llvmpipe Vulkan 1.4.305. These use the actual stage terrain, grass, rocks, trees and farm structures; omit wildlife and distant auxiliary meshes to fit CPU rendering; and use a 2K directional atlas, no MSAA/TAA and no screen-space contact shadows in both comparisons. The old grass shader and exact prior 14 m cell-shadow cutoff were reproduced on the same terrain/camera, rather than claiming this is a full old-build vs new-build comparison. With static camera and frozen blade wind, moving the tire reference from A to B changed 1.06% of lower-half pixels by more than 15 RGB levels of 255 in the old state, versus 0% in the new state. Mean per-pixel lower-half RGB absolute difference was 0.628 versus 0.000607. This specifically demonstrates removal of the discrete patch-shadow change; not a claim of moving-camera flicker or whole-game visual acceptance. The new material rendered without a shader error. The full-scene and TAA-enabled llvmpipe attempts exceeded the shared memory budget; real TAA/MSAA visual acceptance remains the user's GPU test. The evidence is kept outside the repository to avoid shipping diagnostics as game assets.

**Integrated natural meadow:** the next preview combines these shadow/AA controls with real-source Irish vegetation and PBR turf. The F7 grass report and regression inspect the actual new botanical cells (not the superseded blade shader); no caster flips and no dither fade. The browser has its own eight-sampler real-photo turf material and lower plant density, keeping the native twelve-sampler ground and Forward+ profile separate. The earlier controlled software A/B isolates the old grass-cell pop, not the new integrated art or Windows GPU temporal quality.
