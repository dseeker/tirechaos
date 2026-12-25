# Geographic Everest player launch controls

The prior ready screen exposes keyboard shortcuts and a small tire picker
but no visible launch, aim or power controls. This isolated v0.3 fix adds a
responsive bottom bar styled to match authored Descent:

- Earned tire picker, clamped launch speed in m/s, true compass heading (0°
  north, 90° east), a prominent orange Launch action and Garage/Camera/Reset.
- Mouse controls use actual Godot Control input; keyboard A/D/W/S/Space
  interacts with the exact same values. READY rotates the tire and shows a
  golden non-colliding directional marker, not a predicted route.
- The top-left wrapped state and objectives dynamically reserve navigation
  space even in the previous centred Main Menu layout. Real telemetry is
  moved above the measured launcher rather than covering it. The launcher
  hides while the tire is physically running, reappears with Continue at a
  result. Garage opens the same authoritative career profile; menu pause
  preserves the scene. The rest-only completion rules are unchanged.
- Launch is impossible while locked, ineligible tire options are omitted,
  and tire selection locks after the first shot while aim/power remain
  adjustable for the next throw. The selected values never auto-launch.
  Existing Godot native Controls use the project's Web touch-to-mouse
  emulation setting. A synthetic InputEventScreenTouch through the engine's
  actual emulation path adjusted the actual slider without launching; browser
  and physical touch hardware are not verified here.

## Headless actual GUI input

Run tests/run_campaign_qa.py --only everest_launch_ui. Test fixture seeds
only the prior five legitimate eligibility records in memory; no Stage6
score, contacts, position or velocity is supplied. Root viewport pushes
actual mouse press/release events to UI, changes both sliders and uses
keyboard controls to select 90° east and 10 m/s; actual button click
launches the earned 105.23 kg tractor with real physics. Main Menu click,
Escape return, disabled locked-button click and Garage return are actual
GUI events rather than direct signal emissions. The layout check uses
1600×900 logical viewport. A native capture exposed range-sync signal feedback;
now changing displayed slider bounds cannot overwrite the actual legal default,
verified 10.0 m/s remains selected on entry.

[Headless GUI evidence](headless-gui.txt): 40/40 assertions. Untampered
natural run: 4775 score, 10 unique real contacts, 1978.03 m path, actual
settle 2.0083 s, zero linear/rim speed, Jolt sleeping. The actual Garage
button then returned to the existing authored career scene with the same
profile and the garage visible. [Physical score/terminal trace
validation](headless-score-validation.txt) also passed. No native GPU FPS
or mobile touch-device claim.
