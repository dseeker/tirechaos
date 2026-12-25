# Combined landscape art checks

The integrated source at `07d20fc` completed seven suites (132 assertions, all
passing): scenic apron 30, rock landscape 16, biome 21, official native clipmap
11 and actual moving stage 7, Everest calibration 28, atmosphere 19. These
are real headless gameplay/resource checks, not photorealistic screenshots.
In addition, the actual original Irish starter career test completed 16/16:
1,001.499m and 994.963m through two natural runs, 2,057 cumulative points,
four unique physical contacts, three stars, and the earned adult bike and
wheelbarrow unlocks. No previous progression or scoring was injected.

## Caldera coverage beyond camera locations

The new shared geological material field is world-space, driven by elevation,
slope, real lava SDF and warped geological veins. It selects four existing CC0
photographic PBR sets (rock ground, dark rock face, angular talus, weathered
fine gravel). The wet/ash concept uses a real gravel scan as an artistic proxy;
this is not a geological survey or a literal Kilauea ash measurement. Color,
normal and roughness blend together on the near terrain, with a matching common
grade on the optional clipmap and the Web fallback. No collider, traction,
geometry or hazard membership changes. Downhill and lower-basin distribution
is independent of the camera or test-route trajectory.

The `caldera_fullmap_material_qa.gd` CPU mirror evaluated 12,544 points at a
40m sample pitch throughout the actual 4.48km square, excluding the 63 active
lava posts. 19/19 checks passed; all 40 bearing/distance strata have at least
two material contributions, and all four actual source texture sets exist.
This tests the field coverage and asset bindings, **not** shader appearance or
GPU performance. Representative native captures at varying altitudes and
bearings, plus full lower-flank physical outcrop distribution, remain release
gates. The earlier failed ordinary volcanic arch-contact route is not waived.
