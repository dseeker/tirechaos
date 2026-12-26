# Shared golf-style manual shot controls (development)

`GolfTimingHUD` is an isolated `Control` with one compact panel (minimum width 495px, height 144px), angular reticle arc rather than a slider, segmented linear velocity meter with explicit numeric min/max and exact selected values, optional lateral start-position controls, and a high-contrast hold/release control. It contains no physics, scoring, target search, aim assistance, automatic launch or winning defaults. The game validates each actual request.

## Integration

```gdscript
var timing = preload("res://scripts/golf_timing_hud.gd").new()
timing.configure(angle_slider.min_value, angle_slider.max_value,
    power_slider.min_value, power_slider.max_value,
    offset_slider.min_value, offset_slider.max_value, true)
ready_controls.add_child(timing)
timing.angle_changed.connect(func(v): angle_slider.value = v)
timing.power_changed.connect(func(v): power_slider.value = v)
timing.offset_changed.connect(func(v): offset_slider.value = v)
timing.launch_requested.connect(launch) # caller retains its state/validation
# Existing mode update/keyboard: exact backing controls retained, not exposed.
timing.sync_values(angle_slider.value, power_slider.value, offset_slider.value)
timing.set_launch_enabled(state == State.AIM)
```

Keep the original “advance/retry” control for non-ready results. Hide its old ready sliders/button, not their backing state. Disable the old raw Space/Enter launch shortcut while the ready widget handles keyboard focus/input, or ensure the mode receives only unhandled keys so a single explicit release cannot trigger two launches. Set game defaults to minimum speed; do not inject correct target angles. `configure`/`sync_values` do not emit signals, repeatedly calling them cannot cancel an unchanged hold or recurse. `set_launch_enabled(false)` or window focus loss safely cancels a held shot.

Aim: click/drag the actual angular arc or focus it and use Left/Right for .25° steps. Power: press/hold the amber button, the meter moves from minimum to maximum and back every 3.2s, release at the chosen time to request exactly one shot. No auto-fire at maximum. Accessible alternative: click/drag the meter or focus it and use arrows for .25m/s steps, then explicitly press “LAUNCH SET POWER” using pointer/Tab+Enter. Optional start position +/- moves .05m per press. The game may quantize to its own backing slider range; repeated sync reflects actual values without signal recursion.

Standalone actual GUI dispatch regression:
```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/golf_timing_hud_qa.gd
```
The same test can take native actual screenshots via `--resolution 1280x720 --fixed-fps 60 --script res://tests/golf_timing_hud_qa.gd -- --capture-dir=/path`, without any 3D world. Headless checks actual mouse/keyboard events sent to the viewport, explicit charge/rebound/release, focus/cancel, backing slider sync and compact layout. Mode-specific actual flight, scoring and state integration tested separately by mode owner.
