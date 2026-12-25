# HUD objective and Everest navigation layout

Source base f922b6d406e3c5f47a68d00602c7d6508d624070 / tree
9660c169480f26e382365637d8dd7ef6e7c33426. Four game source files changed,
no Avalanche UI changes.

Career: the previous two-line mission/ledger label at y23 shared the y50
equip label. Replace the overlapping anchors with one responsive vertical
stack, distinct mission/ledger/equip rows, measured inside the actual art
ribbons' reserved bounds. No information is removed; the center of the
play view stays open. Everest: reserve the top-right menu button only in
Stage 6; place the status and tire picker in one vertical stack with a
right margin, so wrapped status never obscures a menu or selector.

Native test uses the actual scene and root viewport mouse hits plus F8/Esc.
At 1600x900, 1280x720, 1920x810 physical desktop windows, the project keeps
1600x900 logical canvas. Original software renderer capture run passed 99
assertions, before the executor reset wiped its temporary screenshots/log.
The exact source patch was reconstructed from verified instructions and
committed against the original remote baseline. The regression script
also optionally captures the exact native window rectangle including any
letterbox bars, without resampling the logical viewport screenshot.

    godot --rendering-method gl_compatibility --fixed-fps 120 --path . --script res://tests/hud_objective_layout_qa.gd -- --capture-mode --capture-stage=0 --capture-dir=/tmp/hud-after

For matched before capture run the script on original f922 source, add
--hud-before. Compatibility visual fallback uses an isolated project copy
with the project's .web photometric/TAA flags (both false). No renderer
settings in public source were edited. Everest eligibility fixture sets
only prior-stage completion in isolated RAM, not user's progress or scores.

## Recovered, matched native evidence

Rerun on original f922 and patched source: baseline 63 assertions, patched
107 assertions, both zero test failures. Exact simulated ready/launch
sequence, same renderer and physical tire states. At all three requested
physical window sizes, career baseline mission (510,23,580,49) intersects
equip (510,50,580,28); patched stack lies inside safe X bounds 679.5–1175.5,
with 3 separate label rows y20–42,44–64,66–86. Everest baseline status
intersects centered menu; patched menu x1370–1580, status x20–1350,
picker below label y78. Actual mouse event hit testing and keyboard
navigation worked in both scenes at all three window sizes.

The project's 1600×900 logical viewport is unchanged. Software X11's
desktop client-area screenshots after resizing to 1280×720 and 1920×810
visibly clip or contain stale drawable artifacts, despite the requested
physical window size being correctly reported and logical render/frame
and input checks passing. They are **not valid visual evidence** and
are intentionally excluded from the delivered matched images. Captures
in the evidence ZIP are unmodified actual 1600×900 logical viewport
frames from each physical window condition, labeled as such. The optional
client-area test only verifies screenshot size/save; not rendering quality.
Do not claim Windows GPU presentation quality from software X11.
