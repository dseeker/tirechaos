# Caldera: living volcanic surface and tire thermal effects

The existing 3.2m sinusoidal lava channel, traction, actual tire heating,
0.9s failure threshold and scoring stay unchanged. Volcanic surface material
now animates advecting crust plates, molten fissures, and emerging bubble
crowns; WebGL uses an inexpensive animated approximation with the same mask.
A bounded visual-only particle pool near the player emits ballistic glowing
molten globules, localized burst splashes on actual hot ground contact,
ambient vapor, and thick smoke as the existing exposure rises. Native detailed
quality additionally adds a single localized screen-space heat shimmer;
Compatibility omits the screen read. No new collision objects, forces,
terrain edits, heat source, score or work in other stages.

The tire's actual accumulated heat drives persistent charring, glossy
blistered rubber and small gravity sag at severe exposure; both career and
legacy tire shaders use this read-only visual parameter. It is not a
thermodynamic melting simulation or a change to tire collision shape.
The material state is recorded/restored in highlight playback; ambient
particle trajectories are not replayed exactly. New attempts clear damage.
Particle budgets are 96 detailed native / 32 low-quality or Compatibility,
two batched visual nodes; one additional haze quad on native detailed.
Particle updates use gameplay time and respect existing pause.

`tests/caldera_vfx_qa.gd` stages a real Jolt tire on the existing lava
band; runs the actual contact physics and validates heat-driven material,
splashes, smoke, ambient vents, bounds, natural failure threshold, replay,
reset and absence of volcanic nodes outside Caldera.
`tests/caldera_vfx_views.gd` captures the actual scene at a deliberately
staged contact camera, not an ordinary full-level run or a hardware-GPU
performance result.
