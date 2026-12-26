# Photometric surveyed-mountain daylight pilot

The [Last Light workflow](https://github.com/mromidev/opus-5.6-workflow) identifies the author's actual terrain sources and photogrammetry asset workflow; it does not supply their Unreal level, post-process, lighting settings or shaders. This implementation addresses a measured lighting discrepancy in our own Godot source rather than attempting to import Unreal-specific features.

## What was measured

The actual packaged 2048 × 1024 `kloofendal_43d_clear_puresky.hdr` has a peak RGB component of 65,408 at azimuth 215.947° / elevation 42.979°, matching the geographic stages' existing photometric directional sun. Godot 4.8 image pixel inspection weighted by equirectangular solid angle gives the upper hemisphere source luminance integral:

| Quantity | Raw | Existing outdoor shader IBL ceiling |
|---|---:|---:|
| Weighted source mean luminance | 1.252375471 | 0.473889477 |
| Relative integral | 100% | 37.83925% |

Only 5,148 of 1,048,576 upper-hemisphere pixels exceed the shader's 2.8 maximum-channel threshold. A raw panorama can therefore contribute the bright solar region again as sky fill in addition to the accurately aligned explicit sun. The source integral is not measured on-screen luminance. It does establish why the existing native outdoor shader's cubemap-only solar limit is appropriate here.

## Candidate behavior

With the explicit `--surveyed-cinema-lighting` flag on physically calibrated Forward+ desktop only:

- Everest uses the same photographic HDR sky material as surveyed Swiss and other ordinary outdoor worlds. The existing shader limits IBL cubemap sampling while the visible sky retains its authored high range. Exact panorama, direct sun direction, lux, exposure, camera and atmospheric extinction stay unchanged. Swiss keeps its existing calibrated sky material.
- Both real geographic suns join the existing responsive desktop visual quality groups. Four blended splits retain the ordinary quality preset's first three world-space cascade end distances; only the outer cascade extends 50% (Performance 108m, High 144m, Ultra 165m) for surveyed terrain. Contact shadows remain opt-in, High/Ultra only.
- Performance has no screen-space AO/bounce or volumetric fog. Balanced adds restrained contact-scale SSAO. High/Ultra add low-strength SSIL, low-density near atmospheric volume and higher radiance size. Long-range fog remains the stage's authored altitude profile. The photographed sky is not veiled with a second exaggerated pale layer.
- Existing calibrated photometric exposure is kept unchanged on every live quality change; no auto-exposure pumping or additional lens filters. Camera lens and depth of field remain controlled through the existing cinematic director, not this lighting pass.
- F7/GPUCapture reads actual resource settings for both surveyed stages through the registered environment/sun groups.
- WebGL, native Compatibility and nonphysical project settings retain their existing render profile. No Web-specific code or physics/progression state was modified.

## Verification

The source resource and live settings regression `tests/surveyed_daylight_quality_qa.gd` runs in real Godot:

```bash
godot --headless --path godot --script tests/surveyed_daylight_quality_qa.gd -- --surveyed-cinema-lighting
```

This headless test checks actual material resources, live quality changes via PlayerSettings, exact authored photometric values, normalized browser calibration and real HDR source data; it does not establish hardware rendering quality, actual WebGL pixels, GPU performance or rendered shadow stability.

For the next native inspection, use the same project/quality/resolution/assets/capture pose set in separate invocations:

```bash
godot --path godot --rendering-method forward_plus --script tests/surveyed_daylight_views.gd -- --capture-stage=4 --capture-dir=/tmp/swiss-light-baseline
godot --path godot --rendering-method forward_plus --script tests/surveyed_daylight_views.gd -- --capture-stage=4 --capture-dir=/tmp/swiss-light-candidate --surveyed-cinema-lighting
godot --path godot --rendering-method forward_plus --script tests/surveyed_daylight_views.gd -- --capture-stage=5 --capture-dir=/tmp/everest-light-baseline
godot --path godot --rendering-method forward_plus --script tests/surveyed_daylight_views.gd -- --capture-stage=5 --capture-dir=/tmp/everest-light-candidate --surveyed-cinema-lighting
```

Each inspection writes three native screenshots and a manifest of physical lens FOV, aperture/shutter EV, actual source sites, camera coordinates, sunlight, shadow reach and post-processing. It explicitly refuses Compatibility/headless rendering rather than substituting a weaker renderer. The camera's physical focal length is set, because assigning Camera3D FOV alone is overridden by CameraAttributesPhysical. Let the HDR radiance and temporal AA settle before reading pixels. Native hardware before/after, camera-motion shadow stability and performance review remain necessary before promoting the candidate default.

## Engine references

- [Physical light and camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html)
- [CameraAttributesPhysical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html)
- [Godot Environment resource](https://docs.godotengine.org/en/4.8/classes/class_environment.html)
- [Godot renderer feature differences](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)
- [Godot lights and shadows](https://docs.godotengine.org/en/4.8/tutorials/3d/lights_and_shadows.html)
