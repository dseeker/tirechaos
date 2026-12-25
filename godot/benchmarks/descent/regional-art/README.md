# Regional environment polish

Godot 4.8/Jolt/Forward+, fixed 120 Hz. This is a material, lighting, regional vegetation and visual weather pass, not a reconstruction of actual country topography or a change to terrain physics.

## Art and rendering design

- Highland: soft diffuse-overcast winter-sky photograph, calibrated sky intensity, broad brightest-sky opening rather than a hard invented sunlight disk, cooler atmospheric air perspective and moorland ground. Ireland's own visual profile remains unchanged.
- Dolomites: real textured stone/cliff material, discrete exposed limestone-like strata and talus, lower-shelf alpine meadow and natural 7.7m source fir geometry rather than overstretched little saplings. Distant limestone-tower silhouettes are render-only beyond the playable slope. Each source panorama's measured azimuth/elevation determines the direct light/shadow direction.
- Caldera: dark real rocky PBR assets (Rock041 photo scan + Rock037 authored procedural material), lower sunset input and volcanic haze. Molten surface uses an analytic moving crust-plate edge mask and localized HDR radiant-heat approximation; only the existing lava channel is emissive. Cosmetic drifting ash does not affect tire motion.
- Swiss Alps: a distinct bright partly cloudy pure sky; high-res powder and dirty snow maps, licensed cracked ice PBR on the existing physics-classified ice area, full albedo/normal/roughness for lower green valley, and actual four-tarn site centers/radii/levels driving local submerged gravel/wet-shore appearance. Existing water shader, ponds, depth, skips and routes are preserved. Fir and short turf only occur below the snowline and outside every shore margin. Decorative windborne snow follows the simulation clock and tire.
- Everest: crisp clear sky with matched sunlight and thinner air haze, stronger sharp glaciated background ridges, rocky snow-covered slopes and visibly polished ice. No forest or grassy groundcover on the summit. Stronger decorative spindrift, not a new physics force.
- Distant real scanned rocks sit outside physical map limits. Visual weather uses a small deterministic analytic MultiMesh billboard field and no collision body. Terrain geometry, height samples, friction, pond interfaces, targets and hazard counts unchanged. Existing close terrain PBR and triplanar projections continue to use true normal/roughness data; distant landscape does not imply actual mountain-scale geographic simulation.

## Verified

69 final regional art assertions passed (distinct HDR sky resources and measured sun placement, material bindings, original target/hazard counts and map boundary, real source fir surfaces/outcrops, deterministic weather, original four water levels and physical surface flags, exact art placement outside tarn shore margins, plus eight new scenic shading/near-shoulder skyline assertions). Direct high-detail source placement arrays were tested rather than relying on unsupported dummy-renderer MultiMesh transform readback. Counts:

| Stage | Trees | Grass clumps | Extra distant outcrops | Decorative weather instances |
| --- | ---: | ---: | ---: | ---: |
| Highland (low-detail probe) | 9 | 1259 | 0 | 0 |
| Dolomite | 24 | 2512 | 12 | 0 |
| Caldera | 0 | 0 | 12 | 190 |
| Swiss | 10 | 3877 | 12 | 165 |
| Everest | 0 | 0 | 12 | 280 |

Existing actual headless behavior regressions passed: alpine water 28, extreme 13, open world 16, Ireland art 35 assertions. Three recorded run traces validated sequence, monotonicity, uniqueness, finite state and score-conservation invariants. All **161 assertions** passed in the final regional check and selected behavior suites. Alpine water actual launches continue to traverse separate ponds, including natural skips, and high-speed Everest camera reveal remains grounded in real simulation. Direct stage initialization produced actual native 960×540 frames for Dolomites, Caldera, Swiss and Everest. Visual inspection exposed close background ridges which blocked sky and distorted scale: near scenic shoulders were lowered, tall peaks moved farther away, distant cliff scans reduced and recessed, backdrop texture footprint increased, distant surface masks restricted away from simulation terrain, and Swiss haze/sky fill moderated. The native capture harness initializes a selected region directly, applies software budget before first render, and freezes the real ready scene during static inspection. Software-only native mode disables costly SSIL/volumetric fog and uses 2× MSAA; eventual evidence is actual frames, not a benchmark of discrete-GPU frame rate.

References: [Godot physical light/camera units](https://docs.godotengine.org/en/stable/tutorials/3d/physical_light_and_camera_units.html), [environment and post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html), [Spatial shader reference](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html). Source URLs and license/provenance are in `assets/ASSET-SOURCES.md`.
