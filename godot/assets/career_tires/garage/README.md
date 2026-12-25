# Career garage visual collection

The 15 PNGs are actual Godot-generated renders of the game's existing
`CareerTireArt.build(spec, 192)` mesh and material (no generated or
third-party AI imagery). Each has the same normalized display diameter,
so the numerical OD and weight in the showroom are authoritative, not
the apparent card size. The native hero uses one isolated SubViewport
with the same model, a lit turntable and slow continuous yaw. Web uses
the baked image instead, and hidden desktop garage viewports stop
rendering. Reduced-motion mode stops the hero orbit and gauge animations.

Reproduce card art with a native Godot 4.8 Compatibility context,
non-photometric lights (same as the project's web profile):
```sh
godot --rendering-method gl_compatibility --resolution 1600x900 --path godot \
  --script res://tests/career_garage_card_views.gd -- \
  --capture-dir=/absolute/output
```
The fixed 294x294 region of the rendered model is the only crop; no
retouching or invented geometry. The actual desktop project remains
Forward+ and photometric, with separate calibrated studio light settings.

Regression entry point (use an empty isolated XDG_DATA_HOME / user data
directory; capture-mode avoids saving):
```sh
godot --headless --path godot --fixed-fps 120 \
  --script res://tests/career_garage_visual_qa.gd -- \
  --capture-mode --capture-stage=0
```
Omit `--headless` and supply `--capture-dir=/absolute/output` for actual
native screenshot evidence and live-orbit checks. Unlocking all tiers uses
explicit read-only earned-portfolio metadata, not fake physical campaign
wins. Clicks use real root viewport input; gameplay physics, progression
and persistence modules are unchanged. Native software Compatibility
screenshots validate the logical viewport; desktop Forward+ hardware
appearance and actual browser export runtime are separate checks.
