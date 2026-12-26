# Compatibility renderer quality settings

The quality value in the persistent settings file is unchanged. Before this
fix, Web Balanced and High both used 80% and no MSAA/TAA, so two visible
presets gave the same rendering cost. Native Compatibility instead displayed
"Web high • 80% (WebGL)" even though its actual High was native resolution
and 4× MSAA. The existing nested fallback did execute; the mismatch was in
the preset mapping and labels, not a missing call.

Native Compatibility retains 60%/no MSAA, 80%/2× MSAA, and native/4× MSAA.
Web now uses three distinct 60%/70%/80% bilinear resolutions with MSAA and
TAA disabled, retaining the intended 80% ceiling. The displayed profile names
report those actual costs; Forward+, physics, progression and saved values
remain unchanged. See [Godot resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html).

Headless `player_settings_qa.gd` validates both policies on actual viewport
properties plus the existing Forward+ and settings persistence assertions.
The separate actual displayed Compatibility test must use a real OpenGL window
(e.g. `xvfb-run -a godot --rendering-method gl_compatibility --audio-driver Dummy --path godot --script tests/player_settings_compatibility_qa.gd`
with fresh XDG paths). It uses the real F12/modal/keyboard option selection,
observes the resulting engine viewport properties and saved tier, and verifies
Escape returns to the previous scene. This is not a GPU performance benchmark.
The actual WebGL smoke gate also opens settings by the real canvas pointer, selects all three presets using actual keyboard input, verifies the viewport scale/AA state, and restores High without altering the current run. `--settings-smoke-only` provides a focused browser run and never counts as a full campaign gate.
