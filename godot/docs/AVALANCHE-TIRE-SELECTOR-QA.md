# Avalanche real-class tire selection (WIP)

Exact terrain parent 2002e55. The shared ModeTireSelection API tested here is
byte-identical to 7bcd8a0 / root 9e1c033
(SHA256 b97265a606e3fbf15cc33dc6f4be2bd2815b485b7d2e56f7059978263636d74d).
Integrate that shared script first; this patch only owns Avalanche,
launch-grid, test and runner registration. No change to other Trials.

## Normal player / developer behavior
- Default is explicit "Mixed calibrated storm", same stock three radii,
  width, masses, bounce, friction, initial launch behavior and old local
  record path/payload. Choose one of 15 actual earned career tire classes
  in planning. A specific class uses shared real CareerTireArt carcass mesh
  and earned livery, actual cylinder radius/width, actual estimated bare
  mass, CareerRuntime ring inertia, compound friction and bounce; no
  dimensions scaled to fit. Shared one mesh/material for all its pool
  instances; legacy three variants preserved when switching back. Headless
  builds verify resources but skip visual instances as prior runtime.
- Class-specific records suffix "-tire-<id>" after the existing map/count
  and summit namespace; never replace the mixed leaderboard. Selection
  locked during countdown/run/replay/results. Changing back in planning
  removes prior pool and creates actual new bodies when requested, not
  scaling active bodies. Normally earned selected class can write its own
  completed local result; user stopping does not save. Actual positive
  completed class record still pending full natural-run verification.
- DEV flags or existing hidden DeveloperSandboxSession permit all classes
  but never write a result or layout. Layout Save UI disabled. Custom capture
  also recordless. Legacy stock capture QA historically runs in a separate
  data directory and verifies real completed saved records: preserve that
  exact old stock capture path/behavior. Normal career save is read-only.
- Dynamic launch grid calculates conservative enclosing sphere
  `sqrt(radius²+(width/2)²)`, safe row/lateral separation at least twice
  that envelope plus .35m, map edge clearance, and reserved V setback.
  Distinct row/lane slots across all four patterns, no repeated initial
  position for chosen class. Position seated on actual local slope normal,
  actual cylinder support extent. No new forces. Count options disabled
  if physically out of capacity; requested invalid count remains visible
  with explicit warning and RELEASE blocked, not silently reduced.
- Compact factory ultra capacity 195; 100 is available, 300/500 disabled.
  Summit ultra capacity 1,088 geometrically, all 100/300/500 choices
  available, but this is spatial capacity, not GPU/CPU performance promise.
  No added automated camera cuts; C remains manual. Summit terrain
  unchanged.

## Actual bounded QA

`godot --headless --path godot --fixed-fps 120 --disable-render-loop --script tests/avalanche_tire_selector_qa.gd -- --dev-all-tires --capture-mode --trace=<path>`

22/22 actual Godot4.8 assertions, registered in campaign runner. 15 actual
tire class geometries × 5 maps plus both old and new mountain bounds = 105
grid cases, four patterns, verified each planned initial sphere separation,
map bounds and preview launch positions. Actual normal Factory mode loaded;
100 full ultra mining tire bodies genuinely released, all moving after the
bounded .258s observation; actual Jolt direct-state 4700kg per tire,
2.0145m radius, 1.495m width, ring inertia (6395.97,6395.97,11041.17)
kg m², real mesh bounding dimensions and material, actual class
friction/bounce. No score or terminal natural run claimed from explicit
manual stop. Actual manual formation C event and no DEV result saved.
Fresh-profile entitlement fixture denies giant, accepts child bike,
separate local record namespace, returns to mixed; actual five-body mixed
preview after switch rechecks exact three legacy physical specs. Test-only
profile flags toggled in-memory after DEV test, no fake career progress.

Actual full raw log and JSONL trace preserved. No error lines, only known
local GLB UID fallback warnings (actual texture paths available). No GPU
or native screenshot acceptance and no full selected-class Summit scoring
claim. Full selected-class 100 Summit natural run and actual earned
class-record save/reload should run in dedicated lane next.
