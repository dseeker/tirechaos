# True-scale Everest camera and telemetry prototype

Independent of the original compressed six-stage campaign. The standalone
Everest terrain exposes 1 game unit = 1 m and altitude_m(y) = y + 5000.
This director does not generate terrain, steer the tire, change rigid-body
state, trigger snow releases, affect scoring or change time scale.

A 12km physical far plane reveals the 7.68km terrain, with radius-scaled
near plane 0.08–0.42 m. It clones supplied photometric calibration and
keeps actual camera EV fixed. Wide summit / chase / 24mm cliff reveal
alternate with a closer 35mm airborne tumble shot. Both offsets and lead
scale with physical tire radius and speed; no visually enlarged proxy.
Vista cuts last 1.65 real s with 9s cooldown; a sustained drop returns to
the close tumble view instead of showing the tire as an invisible speck.
Camera translation follows the actual subject; relative framing eases,
avoiding large world-space lag at high speed. Analytic terrain clearance
works on unloaded collider chunks and actual collision ray is an extra guard.
Reduced motion suppresses automatic vistas and slab shot. No camera shake
or chromatic effects.

EverestTelemetryHUD is an optional read-only styled CanvasLayer showing
real altitude, vertical drop, path, speed, spin, airborne time, terrain
clearance and counted received snow release signals.

## Integration API

    var director := EverestScaleDirector.new()
    add_child(director)
    director.current = true
    director.configure(terrain, actual_radius, stage_physical_camera_attributes)
    # At actual player release:
    director.start_measurement(tire)
    # In physics process:
    director.sample_physics(tire, delta, running)
    # In process, pass unscaled real delta:
    director.track(terrain, tire, actual_radius, unscaled_delta, running)
    # Use the actual successful avalanche release signal:
    snow.cinematic_release.connect(director.snow_slab_release)
    # Optional HUD:
    hud.refresh(director.telemetry())

Release point, downhill direction and severity come exclusively from the
actual snow simulation signal; no fake triggers or score bonus. The camera
keeps the tire in view, limits the near event to 2.25 real s and ends sooner
if the tire travels away. Far-off snow slides still appear in the received
release count but do not steal the camera.

## QA (standalone actual physics fixture, not DEM proof)

    godot --headless --fixed-fps 120 --path . --script res://tests/everest_scale_director.gd

Actual Jolt bodies of 0.36, 20 and 4700 kg (radii 0.18, 0.40, 2 m) roll
off a 2.736km physical cliff, tumble, and collide with the valley floor.
The fixture emits a mock snow release **only on actual floor collision**
to test the camera interface; this is not evidence that a real snow
avalanche occurred or that a route across the real DEM is complete.

27 assertions pass. 14,760/14,760 sampled frames retain subject in frustum
with finite camera transforms and terrain clearance, including extended
actual free-fall. Minimum measured projected tire diameter >23.6 px at the
headless viewport without scaling the visual subject. All three receive
one 2.25s camera release shot and return to normal chase. Altitude drop
2.736–2.737 km, actual path 2.79–2.82km, peak speed 345 km/h under the
fixture body's default damping. No GPU/DEM performance claim.

References:
- [Godot physical light and camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html)
- [CameraAttributesPhysical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html)
- [3D rendering precision limitations](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_rendering_limitations.html)
- [Camera3D projection](https://docs.godotengine.org/en/4.8/classes/class_camera3d.html)

## Manual formation drone update

Wire the actual stage C key to director.cycle_camera(). This explicit
selection toggles between original Everest cinematic director and shared
manual 14s formation flight. Manual formation receives/counts genuine snow
signals but never switches to a slab or vista shot. Returning to the
director starts from the actual current camera pose.

The additional real freefall fixture holds manual formation for 15 seconds
per tire before returning to normal director. All 30 assertions pass:
5400/5400 manual formation frames retain subject, actual front and back
positions for all three mass classes, 14,760/14,760 total frames still
terrain-safe, finite and framed, no physics writes and no automatic
interruption. The previous mock snow-signal fixture semantics remain
unchanged. This is a true physical cliff fixture, not a real DEM claim.

## Real DEM heading correction

Integrated DEM driving exposed Godot's near-collinear Vector3.slerp
rotation-axis normalization error. Heading is planar, so interpolate
azimuth with lerp_angle and explicitly reconstruct a unit XZ vector,
guarding invalid/zero horizontal vectors and 180° reversals. Added a
2,000-sample regression for tiny heading changes, reversal and standstill.
All 31 checks pass on the three physical cliff runs, with zero engine
errors and all original automatic/manual shot behaviors retained.
