# Physical camera / cinematic lens pass

## Verified design

Descent now uses the engine's CameraAttributesPhysical focal length and
depth-of-field settings, rather than a constant default 35 mm physical lens
plus an unrelated arbitrary Camera3D FOV. The WorldEnvironment physical
attributes remain the source of rendering DOF/exposure; the Camera3D FOV
is synchronized to CameraAttributesPhysical.get_fov(). This preserves
explicit inspection-camera overrides in native QA scripts.

- Launch 24 mm, chase speed-responsive 24–29 mm, GoPro 24 mm, drone 28–32
  mm, overhead 35 mm, generally f/9–11. Wide focus is the calculated
  full-frame hyperfocal distance (0.03 mm circle-of-confusion estimate)
  or slightly nearer if a blocked camera makes the tire a close subject.
- Water contact 52 mm f/2.8, generic impact 50–65 mm f/2.4, articulated
  wildlife orbit 50–72 mm f/2.4. The orbit focuses on the moving ragdoll,
  racks toward the tire on handoff, and increases camera radius to fit
  nearby paired subjects rather than pretending a wide angle is a long lens.
- Ease focal length and aperture logarithmically and focus in diopters
  on the unscaled camera clock. For each stage, preserve the original
  calibrated aperture/shutter/ISO/multiplier and compensate aperture
  with shutter: N² × inverse shutter / ISO is constant. The exact focal,
  aperture, focus, exposure and target are recorded in camera cuts, sample
  traces and replay frames.
- Native high quality uses Godot's hexagonal bokeh and high DOF sampling;
  low-quality software rendering uses medium sampling. Optional subtle
  radial fringe is a post pass on CanvasLayer 0 below the HUD (CanvasLayer
  1), disabled at aim/chase, low quality, or by L / --no-lens-effects.
  Optional PlayerSettings values lens_strength (0–1) reduce detail aperture
  effects and the fringe; reduce_motion disables shake, reduces orbit sweep,
  and avoids optional GoPro cuts. No autoload is required.
- The 4-second wildlife orbit still moves the physical tire/animal; no
  camera effect adds collisions, impulses, scoring, or freezes physics.
  Camera-only settings and replay lens states do not alter the physics.

## Official documentation

- [CameraAttributesPhysical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html)
  establishes focal length in mm, distance in metres, f-stops, inverse shutter,
  Forward+/Mobile support, and get_fov(). WorldEnvironment use supplies
  default DOF/exposure; Camera3D attachment would override manual inspector FOV.
- [Physical light and camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html)
  explains optical camera settings and 35 mm/50+ mm wide/standard lens classes.
- [Environment rendering / depth of field](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html)
  describes physically calculated DOF; high quality uses more samples.
- [ProjectSettings depth of field bokeh quality/shape](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html#class-projectsettings-property-rendering-camera-depth-of-field-depth-of-field-bokeh-shape)
  supports hexagonal bokeh and configurable sample quality.
- [Custom post-processing](https://docs.godotengine.org/en/stable/tutorials/shaders/custom_postprocessing.html)
  documents CanvasLayer full-viewport screen-reading post passes; our pass
  precedes the HUD so glyphs are unaffected.

## QA (Godot 4.8, fixed 120 Hz, Jolt)

The original regression suite passes: campaign 58, alpine water 28, wildlife
momentum 98, controls 19, extreme 13, playtest 78. New optical suite: 41 assertions, 335 total across these seven suites. It includes
physical focal/FOV/DOF, calibrated stage exposure, natural wide camera,
actual staged water skip and actual staged cow collision, unscaled orbit
timing, subject framing and replay. Measured orbit 402/402 steady frames
focused and framed, 270/270 nearby cow + tire paired frames, 71.49 mm maximum
focal length, ≤1.28% relative focus target tracking error and under
0.00000008-stop instantaneous EV error.

Reproduce: `godot --headless --path . --fixed-fps 120 --script tests/descent_cinematic_lenses.gd -- --capture-mode --low-quality --trace=/tmp/lenses.jsonl`;
validate with `python tests/validate_cinematic_lenses.py /tmp/lenses.jsonl --require-profiles`.
Native optical comparison script `tests/descent_cinematic_lens_views.gd`
compares the same real game scene/camera pose with 24 mm/72 mm; optionally
`--orbit` stages a real collider impact and captures the automatic orbit.
Native software images should not be represented as benchmark GPU performance.

The independent trace validator found physical focal range 24.0–71.48 mm, maximum FOV error 0.0000071°, maximum calibrated EV error 0.000000063 stops; brief rack-focus transition errors are expected before the eased focus settles.

## Native optical comparison

Full gameplay stage rendering with 32 wildlife rigs was killed by the
software Vulkan memory limit before a capture. To isolate actual optics,
the lower-memory tests/cinematic_lens_optical_fixture.gd loads the real
game terrain, physical illumination, rigged cow, hollow tire, pine and
PBR props in a controlled composition. This is native optical QA, not an
assertion that a gameplay run looked like the fixture.

Five inspected native 1152×648 Forward+ images captured two fixed camera
poses. First: 24 mm f/9 (focus 2.157 m hyperfocal, VFOV 53.13°), then 72 mm
f/16 and f/2.4 (both 5.740 m tracked focus, VFOV 18.925°, same EV 13.643856).
Native PNGs are compared without image modification: grayscale Laplacian
variance in the same fixed-pose pixels. Background tree edge energy fell
by 34.8% and foreground grass by 57.0%; selected cow torso edge energy was
unchanged to 0.004%. Thin-lens estimated DOF envelope changed from
3.76–12.08 m to 5.32–6.23 m.

A close tire fixture uses the same camera pose in its aperture pair, looking
at the real hollow carcass at 2.705 m with the 72 mm lens, 18.925° VFOV,
same calibrated EV. f/16 estimated DOF 2.175–3.577 m versus f/2.4
2.610–2.808 m. Tire tread and sidewall ROI edge energy exactly unchanged
while rear rock 738.6→280.6 (−62.0%), cow rear −29.7%, rear ground −45.4%.
Both pair images visibly distinguish crisp tread from softened background.
Exact ROI coordinates, values and physical capture lens state are in
native-optical-fixture.json. A --detail-only flag reproduces the close
tire comparison; the other three frames are the default fixture. One
ObjectDB exit warning remains. No real GPU FPS claim.
