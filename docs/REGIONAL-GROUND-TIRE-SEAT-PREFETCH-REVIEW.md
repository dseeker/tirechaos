# Close-turf prefetch: measured Web camera transition
This future source remains opt-in via `--stable-regional-ground-stream`. No
production defaults, target geometry, physical solver, scoring, camera pose
or terrain meshes are changed.

Actual exported browser joint source f817bdf, QA 3ad8e6a, run 52165594575
exposed +16 new near roots after a legal Highland Free Explore placement and
real B1-SITE-60 collision. A separate read-only actual diagnostic (9fa4fa6,
run 52168628329, artifact 18000030863 SHA256
7f23759f4173baf4e4a7d17d0568cc3ee5ebe896878022ac1ff653b64f5c987c)
identified all 16 additions in close 8m cell (182,-69), 55 deterministic
source roots. The actual READY eye (1447.25,-522.50) was 28.5m from its cell
centre (1460,-548), outside the existing 24.66m camera load shell. The tire's
legal seat (1451,-529) was only 21.0m away. The real impact orbit then reached
(1454.79,-535.57), pulling that previously absent cell into the near field.
No root removal or blocked-near count occurred. Irish normal travel remained
stable. This was real measured Web timing-sensitive behavior, not a native
renderer regression.

The bounded additional low-tier close-cell guard covers only the union of
the camera's existing shell and the actual nearby tire seat (22.5m, only
while the camera is within 12m of the tire). It does not create duplicate roots or
change deterministic geometry, root IDs, shader fade, occupied habitat, per
material mesh or global 4200-instance / 590k-triangle ceiling. Existing
visible camera cells have processing priority. Extra prefetch and residency
use existing reserves and verified fully faded eviction only; a prefetched
cell in the tire guard is not evicted while awaiting the camera. Regular
near-add/remove counters and true initial-prime accounting are unchanged.
Native high tier retains original behavior. New metrics indicate genuine
extra guard cells / roots.

Acceptance: actual low source unit reproduces measured cell and retains
identical node instances; repeat actual browser public legal route through
B1 collision and later orbit/return rather than first timing-dependent
status sample, no near add/removal or blocked near, verified size budgets,
real contact/score unchanged. Existing native all-four physical parity and
real high-tier relocation/quality tests should remain intact. Draw and
capture actual footage: this is a stability correction, not a claim that
current grass art already satisfies the desired dense blade appearance.
