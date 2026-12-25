# Outdoor art regression checkpoint

Godot 4.8/Jolt/Forward+, fixed 120 Hz.

- 181 existing descent assertions across five suites (carcass 48, living-world 29, open-world 16, extreme 10, playtest 78), all exited 0. Final traces validated sequence, monotonicity, uniqueness, finite state and score-conservation invariants. No gameplay physics or stage target coordinates changed.
- 34 high-detail art assertions passed (`tests/descent_outdoor_art.gd`). Ireland's detailed scene had 45 trees with three complete material surfaces, 34,382 grass clumps, 4 non-colliding horizon sections, matched photometric direct sun and the same 51 targets/3 hazards. Shadow budget followed nearby grass cells rather than all grass over the entire map.
- Full native render on CPU Vulkan at 1280×720 was killed amid concurrent workload, and retry with 960×540 full effects did not finish promptly. Native capture script supports an explicitly reduced `--software-qa` auxiliary pass setting (MSAA, volumetric fog and SSIL off; radiance 128). Actual GPU throughput and visual acceptance remain outstanding; do not infer FPS from headless assertions. `tests/descent_outdoor_views.gd` captures actual in-game scene with HUD or close inspection camera. See `RESEARCH.md` for method and official Godot documentation.

## Daylight/canopy correction

The initial reduced-pass native 960×540 image was obtained, but visual inspection showed underexposed grass and black distant blade/canopy stippling. The second correction changes brighter daytime exposure (f/8, 1/250 s, ISO125), 14,500 nit sky background for green regions, more sky fill, 72,000 lux direct sun for Ireland, softer AO/shadows, and fuller scanned leaves. Grass deformation remains physical-contact driven; near ground retains 34,382 modeled clumps, divided into 12 m cells with a 30 m visibility range and only near-tire cell shadows. Ground PBR maps and macro texture variation are retained. The corrected scene passed all 34 art checks again, with unchanged scene counts, collision boundary and target/hazard counts. Capture-only software QA now uses 2× MSAA (volumetric fog/SSIL off); 1280×720 capture in progress. Native visual acceptance and real discrete-GPU frame-rate profiling remain separate from headless checks.

## Mip-safe real leaf atlas

The brighter 1280×720 MSAA2× actual native Forward+ frame was captured and inspected. Grass and daylight improved; far canopy still read dark. Source leaf atlas inspection showed roughly 75% black/empty padding which contaminates coarse mipmaps. Color, normal and ORM are now padded using nearest valid source texel; every valid texel remains unchanged (264,542 per map). Godot imports mipmaps and explicitly binds all three derivatives only to the scanned leaf surface. High-detail art QA now passes **35 assertions**, including a check that this actual material uses the new texture. New native comparison capturing the final canopy pass is pending.
