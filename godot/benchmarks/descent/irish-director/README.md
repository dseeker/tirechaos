# Irish Meadows cinematography (production camera pass)

This pass preserves the outdoor team's independently calibrated lighting, uses
AgX highlight roll-off and explicitly locks physical exposure rather than
metering different amounts of sky/ground during a cut. Focal length and
aperture still interpolate; shutter compensates to hold EV100. Chromatic
fringe is off by default, opt-in with L (or --lens-effects) and capped at a
very subtle 0.00055 UV strength. The F12 lens-strength and reduced-motion
settings still apply.

The director scores nearby unbroken real target positions at 7.7 Hz from
relative velocity (including wildlife gait), miss distance, time to closest
approach and speed. It previews a plausible path, not a promised hit. It
can place a short terrain-fixed GoPro angle with clear terrain line of sight,
and gives priority to actual water/impact events. The GoPro pans but does
not track-translate, and the camera returns to chase once the shot is spent;
no target position or rigid body velocity is set by the director. Roadside
camera re-entry is cooldown-limited and disabled in reduced-motion mode.
The normal chase uses lower off-axis placement, look room towards likely
contact, and reduced downhill pitch. Replay records named shot alongside
transform and physical lens, so the HUD doesn't lie about shot type.

## Reproduce

From godot/:

```sh
godot --headless --fixed-fps 120 --path . --script res://tests/descent_irish_director.gd -- --capture-mode --low-quality --capture-stage=0
godot --headless --fixed-fps 120 --path . --script res://tests/descent_cinematic_lenses.gd -- --capture-mode --low-quality --capture-stage=0
```

With a native Forward+ desktop/driver:

```sh
godot --fixed-fps 120 --path . --script res://tests/descent_irish_director.gd -- --capture-mode --capture-stage=0 --capture-dir=/path/to/frames
```

The optional capture compares the actual natural chase to the reconstructed
previous camera formula at the identical frozen SceneTree pose. It is not
a foliage/art-grade comparison. No generated concept image or staged collision
is presented as actual gameplay. The separate prediction check feeds explicit
camera-only input coordinates around a real target to exercise the director;
it is not a recorded natural collision.

Headless results on original integration base f7524bb:
12 tests passed. Natural release 802/802 frames tire within camera frustum,
maximum EV difference 7.85e-8 stops. In the sampled chase, tire center at
normalized screen (0.403,0.589), versus previous chase formula
(0.443,0.670); increased lower-right terrain/side context, lower camera
height and more lateral displacement. All 44 optical tests pass (including
four-second actual wildlife impact orbit and physical lens replay).

Official references:
- [Godot environment and post-processing / AgX](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html)
- [Physical camera attributes](https://docs.godotengine.org/en/stable/classes/class_cameraattributesphysical.html)
- [Camera3D frustum/projection](https://docs.godotengine.org/en/stable/classes/class_camera3d.html)

Headless checks do not establish GPU image quality or frame rate.
