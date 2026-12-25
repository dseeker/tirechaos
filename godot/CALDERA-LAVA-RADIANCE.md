# Opt-in coherent radiance and fluid skin

Add `--caldera-lava-ropy-radiance` on top of all existing eroded, lava art, refined and ropy flags. Previous appearance remains independently selectable. The actual exposed molten mask, stable geographic charts, underlying heat, obstacles and physics remain unchanged. The new surface radiance uses the same advected flow chart and adds anisotropic coarse/fine thermal variation, subpixel attenuation, warm internal convection, smoother dark reflective skin, and a normalized red-channel radiance cap 0.62 (physical-unit desktop conversion factor 1880). This is an artistic display radiance target, not a measured lava temperature or black-body transport calculation.

Whole-map exact CPU field mirror 17/17: same 787 strongly exposed samples; normalized peak red 0.589, exact zero outside actual hazard; active liquid skin per-coverage red variation 0.282–0.620, 715/787 strong samples evolve, 601/787 show view-footprint detail attenuation. Native near/far matched comparison pending; actual clipping and GPU performance not inferred from normalized field values.

## Actual runtime results

Natural motion 9/9, exact physical JSON compared against original baseline/refined/ropy: 102.410645m natural path, target B3-EXP-00-02, score351, 488 actual lava positions, 487 heat ticks, peak/final4.058333s, 19 splashes, 102 contact smoke, same sustained rest2.008333s and terminal world position.

Native normalized GL (llvmpipe), actual 640x360 world with READY tire and same camera/time, 13 frames: crater/east/NW/SE near, crater/NW far, crater motion. Clip fraction of pixels with any channel ≥250:
- Crater near 17.951% → 1.047%; far 4.192% → 0.604%.
- East near 2.958% → 0%.
- NW near 17.493% → 0%; far 1.966% → 0%.
- SE near 2.910% → 0%.

Crater near warm-red fraction remains 15.897% (prior ropy 31.352%, earlier Voronoi refined 6.006%). NW near warm red retains 15.220% (prior 23.990%, earlier refined 4.014%). Motion clock8→14 changes 70.50% of pixels >5 levels; mean absolute RGB error17.54. The expanded liquid shapes and dark rippled skin remain visible, with less clipped light and internal thermal streaks. Other two sectors become darker but retain visible exposed ribbons. This is a material pilot, not true fluid simulation, texture-derived 3D geometry, photographic reproduction or verified hardware rendering performance. Native Forward+ and final game art acceptance remain open. No default change.
