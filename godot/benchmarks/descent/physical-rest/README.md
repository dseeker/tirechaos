# Physical run completion (v0.3 independent fix)

The player reported a premature "VALLEY REACHED" result while the tire
was still rolling. The authored mountain controller previously froze the
tire at the valley predicate or after 28–53 simulated seconds; geographic
Everest and its prototype also stopped at valley or 240 seconds. All three
controllers now continue physical motion, collisions, scoring and camera
until supported settling. No elapsed-run timeout and no positional finish
inside the playable world.

A single shared RunRestDetector requires full linear speed and rim speed
(angular velocity times actual radius) <=0.18 m/s, <=8 cm anchored drift
over a continuous 2-second simulation window, and a real solver contact,
fluid support or Jolt sleep. Unsupported apexes, rolling/spinning, and
creeping beyond the tolerance restart the window. An out-of-map body
is still a failed run; the authored mountain below-world test now follows
actual floor height instead of an arbitrary absolute Y plane. Nonfinite
solver state is a technical failure with manual retry. Lava still resists the
tire and triggers an overheating warning, not a freeze of a moving tire.

An authored valley crossing is the existing 250-point milestone once per
throw, not a terminal result. Everest's valley visit remains the optional
third-star objective without extra points. Only a genuine "RUN COMPLETE"
can pass the career gate (old saved records are untouched). Physical hit,
score and star requirements, one-time reward and ledger semantics remain.
Only normal rest and out-of-map failure schedule the three-second career
auto-ready. Replay still cancels countdown; for indefinitely long runs the
in-memory replay buffer retains the latest four minutes (3600 samples at
15 Hz), avoiding an unbounded allocation. This cap never ends a run.

## Actual headless proof (Godot 4.8/Jolt, 120 Hz, isolated capture mode)

Run tests/physical_rest_qa.gd and the strict validator via
tests/run_campaign_qa.py --only physical_rest. See
[controlled test](controlled-physics.txt) and
[selected trace events](controlled-terminal-evidence.json).
17/17 assertions passed; full trace score uniqueness and conservation and
the dedicated physical-rest validator passed.

Explicit local fixture staged the real child tire just before the old
Irish finish, placed a real breakable tray 5 m beyond it, and set test elapsed
time to 300 s (old cap 28 s) without injecting score or contact. At crossing,
true velocity was 11.85 m/s, path 1.795 m, score 250; then actual physical
tray collision at x115 increased path to 6.409 m and score to 570. Unique
hit, 10.84 m/s contact, real finite-mass prop response. Tire remained RUNNING,
recross did not add another milestone or hit. On controlled flat support,
actual tire settled for 2.0083 s, .0417 m/s center & rim speed and .0746 m
drift. Then RESULTS and three-second countdown; replay canceled countdown,
manual retry preserved score, boundary crossing at 9.91 m/s failed without
completion bonus, and auto-ready did not launch a new shot.

Natural regression evidence from this branch before updated test labels:
- Career hit runtime 31/31 (natural child hits, auto-ready, retry/refill,
  replay, true boundary failure, ten real staged distinct hits and unlock).
- Natural Swiss/legacy Everest 28/28; true rest after valley visits and
  independent water trace validation; no forced endpoint.
- Natural geographic tractor 21/21: 4775 score, 10 real unique hits,
  1978 m path, ordinary physical rest gave 2 stars, direct Stage 6 progression.
- Natural 4700 kg ultra giant, 90° at 4 m/s: previously stopped at valley after
  4253 m path and 2533 m drop, now continued untouched to actual eastern
  boundary x3840.07 after 5138 m path and 3010 m drop (49 real unique hits,
  score 22295); correctly OFF MAP, no stars. 120° retry also left map,
  cumulative 77 genuine hits / score 34295. High score does not waive failure.
  Final independent rerun used 90° at 4 m/s then 0°, 270°, 330° at 0.5 m/s: 47/47 giant checks passed and full geographic trace validator verified score conservation. All four ended genuinely off-map; 59 cumulative genuine hits, 26,295 score, zero clears/stars. Legal giant settling route was not found in this small search. A giant result cannot be claimed as a clear after this fix; route balancing (and potentially larger real terrain extent) remains open. Ordinary tractor progression and all six legacy authored campaign clears are verified. No fake rest or score override.

These are simulation and trace results, not a native GPU/performance claim.

Final focused [regression summary](regression-summary.json): 7/7 suites, 336 assertions, 7 trace validations including actual six-stage legacy campaign 66/66, extreme 13/13, Alpine 28/28, pure career progression 102/102, physical-rest 17/17, mastery runtime 89/89, and geographic prototype 21/21. [Geographic scoring evidence](geographic-score-evidence.json) retains all 59 real physical hits plus earned ledger increments and terminal outcomes. Capped general event history no longer limits score audit: distinct physical score events are retained separately.

Additional actual regressions: living world 29/29, playtest 78/78, open-world 16/16, route sweep 8/8 (all four trace validators pass), and [persistent save/reload 7/7](persistence.txt) using real legal varied Irish throws and actual settling, then new scene loading. No stage score/target injection.
