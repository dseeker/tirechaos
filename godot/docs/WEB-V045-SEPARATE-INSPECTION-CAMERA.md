# Separate actual shared-world WebGL inspection camera (held)

Source-only successor of 6f662cb98472471548943f16a5f038537f0e9f7f.
Public a03888 v0.4.5 source is the baseline; optional circle bounds and native
High sampling remain default-off and no saved preference is changed. Nothing
here is a release, rendered proof, quality approval, or a retry authorization.

Actual official 52554962055 retained all 360 actual PNGs and proves that all
60 moving tire/velocity/tick/distance/score/hits/world material clocks agree
across the three old source arms, but the **real gameplay camera** transform
differs in all 60 moving frames due render delta; 13 FOV rows differ. The
original exact gameplay-camera gate remains RED/not substituted. Its 60 READY
pairs are exact and visually unchanged. Preserve exact stock physical RED
evidence at 50a0711b; a separate later public/current default-off diagnostic
found all 1020 actual rows exact, without claiming the initial divergence's
cause. See 4de60ff4 and 39cb61a3. 

Explicit `?qa=1&temporal-review=inspection&temporal-aligned-launch=1` creates
a 960x540 **separate SubViewport** using the actual game's World3D, actual
models, materials, lights, shadow meshes, animation and physical pose.
Its fixed 55-degree lens looks at the current tire from (-2.2, 1.45, 2.1)m
relative to its center, with 1.25m minimum terrain eye clearance and a -.08m
look offset. The observer retains actual pre/post-draw body, frame, world,
inspection and gameplay camera identity; the gameplay camera stays current
on the root viewport. It never writes game camera pose, time, solver, scoring,
body, terrain or material. The explicit aligned QA dispatches the same real
DOM Space pair at the final READY draw, uses actual unpaused 1x legal launch,
and requires six pre-roll ticks8..48, READY60 and RUNNING ticks56..528 in
exact order. No nearest tick, registration/interpolation, frozen animation,
physics mutation, or relaxed original gameplay-camera gate. Render scale and
AA settings copy actual root settings to the separate viewport only. The
runtime inspection viewport is removed after capture, including failures;
actual full route monitoring continues unchanged under 2700s/90s progress
bounds to natural stop, score/hit/audio, auto-READY. Inspection rendering
adds work, so it cannot establish gameplay render performance.

The new independent aggregate uses exact actual frame, solver, body, clocks
and inspection camera identity, retains original gameplay camera match count,
requires 120 ordered pairs, strict full negative PNG equality plus exact
world/projected geometry, and actual visible moving positive difference.
Circle requires visible source-declared hero union +8px ROI differences
without hiding the stock shadow; sampling is a separate experiment requiring
identical physical shadow geometry and visible moving raster change. Both
retain outside ROI and matched world/projection grass probes (2px, potentially
occluded), without retrospective thresholds or automatic visual acceptance.
Positive raster differences alone are not quality improvement. The original
aggregate accepts only images mode; inspection cannot substitute for it.
No arm success if terminal/impact/audio fails. All original raw official RED
artifacts and result documents remain intact.

Local checks: 40/40 Python synthetic/unit checks; isolated actual Godot
4.8 parser and toy viewport input + shared-world independent-camera witness
16/16, including root camera and frozen toy body unchanged on attach, actual
pose check and detach. This is not a full project parse, raster draw, actual
gameplay session or hardware proof. Full exact project import/parser, one
immutable export, three independent software WebGL2 arms, full raw artifact
checks, and real user hardware review remain unexecuted. No workflow enabled.
