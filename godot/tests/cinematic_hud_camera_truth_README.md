# Held optional CinematicHUDArt camera status follow-up

Source-only follow-up on exact `5546a0e119239500e6a63be023fc70ad1ebd20fe`; optional HUD remains startup-latched, original/default off and explicit negative win. Compose the independent published-base HUD/settings truth patch `bb3c06725dc0ff3b63043bc912ca6533f32e79f8` first (verified runtime hunks apply against 5546, never overwrite whole files), then this optional HUD-only patch. It expects the composed `Descent.camera_status_badge` helper in the regression fixture. Only optional `CinematicHUDArt` and this test/documentation are changed. No formal candidate or main update, no hosted run.

The existing compact identity ribbon retains its original 390px text span, no new panel. Actual full mode/camera/surface/slow factor display is measured with the existing actual font. Compact only when full text cannot fit at 11px: shorten the mode label and redundant spaces, then use clear `SLOW` instead of `SLOW MOTION` where needed. Current supported modes/no-record semantics, camera names, ground surface, and actual slowdown factor are all retained; no current tail truncation. Fallback for an unexpected future longer mode shortens its prefix. Existing C/P/M actions preserved; add L OPTICS and label reduced overlay on actual Compatibility/Web capability. L is the existing scene-only overlay action, not new runtime optical behavior or a guaranteed setting. No physics, effect defaults, renderer/shader or animation changes.

Actual Godot 4.8 headless control/geometry fixture in private isolated composed source: verified exact 5546 optional HUD, HUDMotionReview and ExperimentalFeatures blobs plus exact previously rebased Descent, DescentHUDArt and PlayerSettings files. Six capability/flag arms (explicit Forward+/Compatibility fixture × default/active/negative) all 14/14, 84 total. Each arm checked 504 composed actual badge strings (four modes × nine cameras × seven surfaces × live/slow), 64 compacted, maximum actual width390px/minimum font11px, all real status/no-record cues retained. Actual optional Control geometry across 1280×720, 1920×1080, 2560×1080, 1024×576, 900×600, 390×700 confirmed fixed identity span, centered footer and objective gap. Native footer 262px, reduced Compatibility footer328px. Actual registry default/explicit negative off; simulation clock unchanged. These are actual control/font geometry tests with explicit headless capabilities, not native/Web renderer pixel evidence or full-scene UI claim.

Example after composing both source patches:

```bash
for capability in forward compatibility; do
  godot --headless --path godot --fixed-fps 30 \
    --script tests/cinematic_hud_camera_truth_qa.gd -- --qa-capability-$capability
  # Repeat independently with --hud-motion-review and with both
  # --hud-motion-review --no-hud-motion-review (explicit off wins).
done
```

Future genuine visual qualification should render the optional HUD at those representative sizes in the actual game with real surface/slow-motion transition, test physical L input and actual settings state on both renderers, and retain actual screenshot evidence; do not infer raster behavior from geometry alone.
