# Moving impact cinematic — actual physics and camera telemetry

Descent ordinary target and rigid scenery impacts now use a true moving 4s shot, rather than a subsecond fixed hero offset. Real contact/tire and moving debris are tracked; camera executes eased dolly and 123-degree orbit, zoom/rack and blended live chase. Camera motion uses monotonic display-frame clock independent of physics time; fixed-step headless tests use deterministic unscaled engine frame. Time factor eases in to .30, holds, then interpolates back to 1.0; cooldown 4.5s after the shot. Actual acceptance triggers include resisted distinct light bicycle hits, not mass thresholds or ground contact. Manual camera and reduce motion bypass automatic slowdown/cut; no changes to Avalanche.

True-scale Everest uses the same camera-only sequence on actual accepted solver target contact; stage owns global time scale, reset/retry/navigation cleanup. Geographic DEM and loaded terrain ray protect the camera. The shot follows actual moving target body, not fabricated debris or a forced tire path.

Evidence (headless Jolt, not GPU images):
- Natural 0.36kg starter bicycle, B0-LIGHT-01, 11/11 assertions. Ordinary score320, 4.0 unscaled seconds, 8.435m camera movement relative to tire, 117.8° relative orbit, 24–57mm actual lens, 0.30→1.0 scale; tire framed 480/480, nearby actual moving pair 283/283, min terrain clearance 0.895m, recovered CHASE.
- True-scale Everest controlled local initial approach to an existing authored target EVEREST-TARGET-1452; genuine solver hit and ordinary score580, 11/11 assertions. 4.0s, 13.667m relative camera movement, 127.8° offset orbit, 28.88–47.47mm lens, .30→1.0 time scale, tire framed 479/479, near actual moving pair 283/283, minimum DEM clearance .650m, CHASE. No target, event, score or outcome injected.
- Manual and reduced-motion natural starter fixtures each 3/3, real hit but no automatic hero or time slowdown.

From project godot/:
    godot --headless --path . --editor --import --quit
    godot --headless --path . --script tests/impact_cinematic_qa.gd --fixed-fps 120 -- --trace=/tmp/impact.jsonl --trace-stride=4
    godot --headless --path . --script tests/impact_cinematic_qa.gd --fixed-fps 120 -- --manual
    godot --headless --path . --script tests/impact_cinematic_qa.gd --fixed-fps 120 -- --comfort
    godot --headless --path . --script tests/everest_impact_cinematic_qa.gd --fixed-fps 120 -- --trace=/tmp/impact-everest.jsonl --trace-stride=4

For real native capture: run starter fixture in native renderer without --headless, append -- --out=/tmp/impact-frames. The script captures six actual frames of the natural contact without manipulating camera positions. Actual native/Web renderer validation is separate from headless telemetry.

Final regressions: 44/44 original actual physical-lens, water and moving wildlife
orbit/replay checks; 16/16 original open-world gameplay checks; unchanged
natural starter career clear at 1251 points, 6 distinct physical contacts,
adult bicycle unlocked. Existing career regression disables cinematics by
design; the dedicated natural starter cinematic fixture above leaves them
enabled. No native frames claimed: shared executor memory too constrained
for a reliable live renderer at this point; capture script is ready for
a real desktop or separate software renderer. Current Web logic uses the
same position/FOV-only camera pose, physical lens object remains an optical
model even with Web depth-of-field disabled. No Avalanche files changed.
