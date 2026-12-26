# Outdoor look: source diagnosis and opt-in native candidate

Scope: stable release checkout `62331b0` and WIP `dd5b39e`; official Godot 4.8. No visual acceptance or release change. User's trailer was actual software Compatibility, not Forward+ GPU footage.

## Actual source differences and probable flatness

* Both stable and WIP `descent.gd` explicitly set low visual quality for Compatibility. `WebProfile.apply_environment` removes SSAO, SSIL, SSR, SDFGI, volumetric fog and glow, selects a constant color ambient contribution (not photo-derived directional sky), Filmic instead of AGX, and removes physical camera exposure. `apply_sun` substitutes dimensionless direct light, orthogonal single shadow projection, maximum 35 m shadow distance, no contact shadows. Many separate geometry/asset budgets also use Compatibility. These are deliberate project decisions, not proof that all current renderer APIs are unavailable: the Godot 4.8 docs now describe limited Compatibility SSAO. Web shadow/performance changes are handled separately.
* Native remains physically calibrated: actual project settings Forward+, light units true, true camera exposure, environment AGX, skylight radiance from local photographed HDRs, sun angles derived from panoramas, direct measured-unit lux, TAA/MSAA, aniso mips and 4-split 72–110 m dynamic shadow profiles. An HDR panorama on its own does not substitute for physically plausible local shadow/indirect light. Actual `outdoor_sky` shader clamps cubemap peak to avoid double sun. Native sky fill is .94 Irish and 1.08 Highland and SSAO intensity 1.12 with default zero direct-light/AO texture contributions. This can leave contacts soft, trees/rocks/cows look detached, and distant terrain still lacks cast shadows. These are hypotheses until real Forward+ matched frame and temporal motion comparison.
* Actual native Irish turf binds twelve photographed color/normal/ORM maps, uses explicit gradient sampling and anisotropic mip filtering. Web turf samples five including only one normal source. Native turf fades normal depth and AO at distance; new native regional landcover uses real normal/ORM but reduces them at distance, its Web shader uses color mixtures, preset roughness and specular only. No amount of color grading restores subpixel ground relief, richer scanned geometry, local contact detail or actual silhouettes. Surveyed WIP landcover/terrain/vegetation assets improve source authenticity but remain individually opt-in and not all source changes are visually accepted.
* Real photographic material scale, geometric silhouettes, varied habitat and subject camera placement must be addressed independently. Camera/trailer direction is a separate workstream. WIP mapped Irish leaf/apron corrections dd5b39e await actual calibrated Forward+ or Compatibility capture. Prior actual diagnostic found black horizon strip caused by mapped apron material, resolved by legacy shader path; source-only padded fallback and natural leaf tint have not yet been rendered.

## Bounded candidate

Launch normal native desktop with `-- --desktop-outdoor-contact-look` and existing stage/profile flags as appropriate. For detailed Forward+, physical light units only, Irish and Highland only, and original sky/AGX setup only:
- reduce original ambient sky energy 20% Irish, 10% Highland (preserving softer overcast);
- SSAO radius 1.28 m, strength 1.50, power 1.50, sharpness .76; direct light and existing AO texture contribution .12 (small intentionally artistic cavity approximation);
- do not change sun, camera exposure, tone mapper, background intensity, fog, SSIL, dynamic shadow distance/cascade/contact settings, terrain/target physics, scoring, or any asset. The previous separate grass contact pass remains off by default to avoid shimmer. Does not conflict with separate atmosphere pilot. No low quality/mobile/Compatibility/Web activation. Off by default.

This is a candidate for real A/B, not proof of improvement. Actual resource test `godot --headless --path godot --script tests/desktop_outdoor_contact_qa.gd` passes 16/16, actual project-context MountainWorld script parse passes. Headless never pretends to render this profile. No actual Forward+ comparison in this source-only lane.

## Visual gate

Use real same mapped cameras and normal gameplay from a GPU Forward+ build (original physical light units and TAA). Same quality, exposure, stage geometry, sun and camera. Opt-in only changes resource values. Record view close-up (tire shoulder/road/cow/stone), mid-range and wide; compare under/overexposure, contact readability, shadow acne, moving grass sparkle, temporal trails, frame time and VRAM. Reject if merely darker, noisy or inconsistent. Separately test baseline with flag off and verify Web is unchanged; do not promote until actual visual and performance proof. For further meaningful distance relief, evaluate cascades in a separate A/B, preserve near stability, and do not globally increase shadow reach or enable costly GI without budget; far landscape needs real terrain-level occlusion and local material/geometry detail.

Official Godot references:
- [Physical light and camera units](https://docs.godotengine.org/en/stable/tutorials/3d/physical_light_and_camera_units.html)
- [Environment and post-processing](https://docs.godotengine.org/en/latest/tutorials/3d/environment_and_post_processing.html)
- [Godot 4.8 Environment properties](https://docs.godotengine.org/en/4.8/classes/class_environment.html)
- [Godot 4.8 Light3D properties](https://docs.godotengine.org/en/4.8/classes/class_light3d.html)
