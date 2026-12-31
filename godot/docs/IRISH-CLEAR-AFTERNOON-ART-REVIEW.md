# Irish Meadows: optional clear afternoon source lighting

Original cloud-filled Sunflowers remains the default. This independent startup option `--irish-meadow-afternoon-review` (negative `--no-irish-meadow-afternoon-review`) loads the original verified 2K Poly Haven CC0 Rustig Koppie pure sky only on the ordinary Irish regional meadow, not mapped terrain or other stages. It does not replace the existing atmosphere pilot, alter render quality, camera exposure, terrain height, collision, traction, score or target placement.

## Source and rationale

Actual Godot 4.8 raw RGBE readback of source illuminance proxies:
- Sunflowers: solar azimuth 216.12°, altitude 42.98°, clipped hemispherical mean luminance .481723.
- Rustig: azimuth 214.892578125°, altitude 28.388671875°, clipped mean .274036, original higher sky row (7.2–10.8°) median RGB .191406/.351562/.671875. The first actual Web render proved a flat use of this higher row as horizon fallback visually unacceptable (saturated cobalt stripe), so the held correction uses actual same-azimuth photographed row v=.495 (0.9° above tangent), median RGB .351562/.417969/.535156, real azimuth p10 .292969/.335938/.4375 and p90 2.078125/2.265625/2.34375; only below tangent transitions into the existing neutral lower atmosphere. The original source sky above v=.495 is unaltered. Stock cloudy shader and all lighting/physics policies unchanged.

On 425 source terrain posts the existing 43° solar angle occluded zero posts in a 512m terrain horizon probe; lower 30°/20° angle raises directional-light slope contrast, but is not alone a guarantee of photo realism. The clear source has fewer clouds than the current source, not a geographically captured Irish scene. The native direct clear-light artistic calibration is 76 klux, 5500K, no claim of measured source lux. Web uses its existing Compatibility dimensionless illumination path. Pond and brook reflect the exact same selected HDR panorama and direction. The native lens effects continue consuming the source solar direction.

No painted cloud shadows, new fog filter or saturation boost. No additional quality fallback. The existing actual ClayJohn compute clouds and atmosphere pilot remain independent; a consistent world-anchored volumetric cloud shadow receiver is future work.

Actual matched native and exported Web image comparisons are required before acceptance. Physical Windows GPU and user interpretation remain separate.

Web export explicitly preserves the optional candidate 2048×1024 linear RGBE import (lossless, no resize, same HDR exposure/no-mips semantics, only stage auto-compression disabled). The pre-existing default Web textures and original strict pack budget are not changed. Actual exported browser output remains a separate qualification.

The first same-azimuth strip removed the rejected cobalt RGB(56,107,191) band in actual exported Web, but retained visible vertical source-row stretching in the groundward sky. Narrow correction preserves photographed rows through v=.499 (0.18° above tangent), true per-azimuth strip only until approximately 2.6° below tangent, then the original source tangent-row median RGB .345703/.380859/.494141 before the existing lower neutral atmosphere. No exposure, source light, water reflection or physics change. Original cloudy OFF remains exact. Requalify actual native and exported Web; editorial improvement still separate.