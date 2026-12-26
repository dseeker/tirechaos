# Compact manual shot HUD and state-aware dock

The shared GolfTimingHUD keeps the same aim, power, offset and explicit
launch signal interfaces. No shot defaults, tire properties, collisions,
scoring or record namespaces change. The new optional `configure_loft`
returns the actual SpinBox used by Ring Toss (including larger numerical
entry and separate ±1° controls). No assisted launch is added.

The ready dock is centered rather than spanning the full scene. The aim
control is 238×76 logical px instead of 49 px high, the offset buttons
stay together around their readout, and power and launch actions remain
clearly distinct. Ready width 1,030 Bowling/Curling or 1,100 Ring Toss,
clamped to the viewport; live state uses only 570 px wide for short modes
(or 720 for long terrain status), and next-result dock is 710–760 px wide.
The top title and score panels are smaller, with no central heading over
the arena. Live/result readouts show the existing state, actual speed,
points and next action instead of an empty full-width disabled dock.

Actual lightweight Godot UI-only fixture `compact_trial_hud_layout_qa.gd`
uses the real mode UI builders without constructing worlds, running
physics or writing records. It verifies logical 1600×900 at physical
1280×720 and responsive logical widths 1280 and 960, all with actual
viewport-dispatched pointer and keyboard events. It tests control bounds,
aim arc, clustered offset, loft, selected power, focused launch and
keyboard hold/release, and ready/live/result dimensions: 90/90 passed.
The live/result strings are UI fixture values, not gameplay results.

An actual input audit found Enter could reach both a focused BaseButton
and the global mode hotkey, producing two launch requests in a mode UI
fixture. The guard now lets focused GUI buttons or numeric fields own
accept; global Space/Enter still launch from non-button focus. This also
prevents keyboard hold-to-charge from prematurely launching. The test
measures exactly one request on keyboard accept and one on charge release.
Actual previously proved normal-world pointer launch remains a separate
regression. Full-world and native visual confirmation remain pending.
