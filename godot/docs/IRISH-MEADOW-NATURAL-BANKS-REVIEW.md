# Irish meadow natural banks — held source, opt-in

Exact base: 125eda7c3a2a2714bc5d83d9ad358c98f3011347. Feature
`--irish-meadow-natural-banks` / `--no-irish-meadow-natural-banks`;
default OFF, explicit negative wins, requires rolling meadow terrain.
No geographic survey claim: these are authored naturalistic shapes over
the existing regional elevation base. Existing source licenses unchanged.

The prior pond shape allowed only ±11% angular variation and the
brook used symmetric width. The new shape uses a broad side bay,
inward shoulder and second lobe with site-specific angle, not
trajectory-conditioned geometry. Existing pond centers, water levels,
nominal radii and shallow center bed are retained. The official
playable water query and physical basins share the same new angular
distance. CPU-baked canonical depth mask discards outside terrain
even when it is below the water plane: native/Web shader no longer
reconstructs the old ellipse in this branch. Existing depth texture
formats and interpolation remain. Pond rectangle extent and query
bounds conservatively cover the new shape.

The brook uses side-specific continuous width and a broad alternating
pool/riffle pattern. Its center curve/longitudinal water level remain
exact; the same side widths drive basin, playable query and water
mesh cross-sections. Outer dry bank blend remains smooth. Wet-tile
visual LOD conservative bounds use enlarged pond extent and both
brook half-widths. All new visible terrain and water derive from the
actual 2m physical collision height. Original Swiss tarns and saved
OFF paths retain their original masks and geometry. No changes to
forces, scoring, camera, contact thresholds, objectives or prop logic.

## Pending independent qualification

Pure engine profile fixture:
`godot --headless --path godot --script res://tests/irish_natural_banks_profile_qa.gd -- --v04-world-preview --irish-starter-terrain-review --irish-rolling-meadows --irish-meadow-natural-banks`.
Repeat with explicit negative (even when positive and negative both provided).
Fixture compares actual queried water geometry, native terrain collision
samples, exact wet visual LOD coverage, bank gradient and opening parity.
This is source geometry proof only, not a rendered or full-run claim.
Then requalify original four physical Free Exploration water crossings,
seven first-run headings, extended routes, matched native water/shore
camera and real hardware quality. Current validated rolling source is
the default fallback. No hosted activation in this source-only lane.
