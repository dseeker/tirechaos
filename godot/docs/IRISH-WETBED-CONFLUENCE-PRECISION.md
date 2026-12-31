# Actual wetbed source arithmetic / confluence precision

Held art-only candidate; no physical water/ground source, collider, coverage,
score or camera change. Old original full 163,561 lower-source coordinates
were already strict GREEN in both actual renderers. Expanded 188,571
tributary-source coordinate matrix exposed nine wet false-negative pixels,
zero dry leaks. Actual CPU audit found one lower depth-boundary pixel x594
above .025m physical cutoff by 1.469µm at the representable world point;
its stored float32 ground remains above cutoff by .863µm using exact source
water level. Closest eligible true dry main stored depth margin 4.478µm.
A true dry tributary lateral sample x615 has exactly zero width margin;
therefore no lateral threshold widening or inclusive width test is permitted.

Evaluate the identical canonical source river level's cubic relative to a
16m anchor with split high/low datum and small relative terms only at lower
depth-boundary cases rejected by the old arithmetic. Same strict .025m
threshold, no depth/width epsilon expansion. Stable relative Hermite avoids
center cancellation while retaining strict lateral width. At the shared
confluence seam only, if both actual source depths pass and actual
tributary lateral test passes, either side of the mathematically shared
edge is water (tributary west, main east). Resolve 50µm floating-point seam
ambiguity without painting dry outside the tributary boundary. Legacy
pond/brook/pool-only code and prior already-positive lower outputs unchanged.

Original raw RED kept. Both previous historical source-grid exact labels
and new actual representable coordinates must be recorded independently;
six physically dry double-coordinate labels changed when represented as
the actual float32 world position. This is measured, not a gate waiver.
Actual raster, no dry leakage, and original grid regression remain required.
