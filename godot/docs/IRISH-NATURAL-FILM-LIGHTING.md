# Irish Meadows: native natural film daylight review

Held, default OFF, native Forward+ physical-units only. Explicit negative
`--no-irish-natural-film-lighting-review` wins. Positive only for ordinary
IrishRegionalTerrain, actual cloud-rich Sunflowers Pure Sky panorama, not
mapped terrain, clear afternoon source or separate atmosphere pilot.

## Measured source / actual photographic reference

Existing 2048×1024 Radiance RGBE panorama (no new static asset). Direct source
luminance peak azimuth 216.123°, elevation 42.979°. Solid-angle integration:
1–4° cone direct horizontal/remaining sky ratio 2.01–2.10. Raw relative
linear RGB direct≈[1,.786,.440], diffuse≈[.921,1,.997]; approximate chromaticity
CCT direct 4436K, diffuse 6799K. HDR exposure and source white-balance are
not absolute calibrated illuminance. Candidate direct 5200K/70klux is a
restrained photographic adaptation, not claimed field photometry.

Actual prior V6 matched close-field green ROI RGB median114/133/54,
luminance 10–90 percentile .447–.506. Real Sligo grassy crop106/158/31,
.459–.586; real Dingle broad field crop78.5/99/35, .169–.434 (different
photographic exposure, terrain and time, not pixel targets). The V6 contrast
range was narrow and yellow-green, so do not simply desaturate or darken.

Godot's official Environment docs state ambient_light_energy is ineffective
at ambient_light_sky_contribution=1.0; changing old ambient scalar alone does
not fix this source. Calibrate only the cubemap pass in existing source sky
shader with .70 radiance balance. Actual visible HDR source, panorama
azimuths, sunlight direction, source texture/sky resolution and all geometry
remain intact. Native AgX contrast1.48/white12/pre-tone exposure .95 uses HDR
tone operator, not clipping-prone after-tone contrast. Existing local SSAO
only strengthened if already authored on. Existing shadow bias/cascades,
grass contact shadow choice, fog, camera and physics untouched.

Primary docs: https://docs.godotengine.org/en/latest/classes/class_environment.html ,
https://docs.godotengine.org/en/stable/tutorials/3d/physical_light_and_camera_units.html ,
https://docs.godotengine.org/en/stable/classes/class_directionallight3d.html .

Qualification requires actual matched native stock/positive/negative views,
actual source scene resource checks, unchanged geometry/physics/camera,
visible foreground and vegetation detail, no sky/cloud clipping or harsh
black shadows. Technical green is not editorial/photo/GPU acceptance.
