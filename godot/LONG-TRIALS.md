# Long downhill Tire Trials
Speed Demon has three real downhill courses (320/650/1000m horizontal,
94/205/340m drop, 6/9/12 swept physical gates) and 5 named sectors per
course. Increasing performance tire sizes and explicit physical drag
profiles let higher stages attain larger real linear speeds; no
velocity injection, mid-flight steering, checkpoint teleport or scoring
substitution. Tire path distance, elapsed time, sector and peak velocity
are measured. Time bonus scales to each course's length. A separate local
LONG COURSE record table preserves older short-course records.

Dizzy Derby now has three rolling outdoor courses (180/280/400m), a
physical articulated seven-body/seven-joint dummy, actual axle spin
points, and a safety meter driven by sustained excessive speed/spin and
true normal-speed shocks, rather than ordinary tread recontacts.
Natural ground contact churn previously falsely added dizziness every
time the compound tire briefly re-contacted the surface. The nominal
launch can now survive the full course, and excessive velocity still
ends the toy dummy run safely. No injury modeling.
New sloped natural shoulders, scanned terrain materials, roadside
decorations and sector gates surround both tracks; the legal physical
course remains open-edged and a bad launch fails rather than being
steered back automatically.

Measured Jolt probes at 120 Hz, nominal 9m/s straight launch:
- Speed Demon 337m / 21.83s / 68.7km/h, 6/6 gates.
- Speed Demon 686m / 31.20s / 105.3km/h, 9/9 gates.
- Speed Demon 1062m / 37.73s / 128.0km/h, 12/12 gates.
- Derby 187m / 45.10s / 27 actual spins, finish.
- Derby 289m / 59.35s / 42 actual spins, finish.
- Derby 412m / 81.76s / 60 actual spins, finish.
- Derby stage 3 high launch 14m/s: genuine safety stop at 0.96s.
These are real game simulation times, not wall-clock rendering performance.

The focused fixture `tests/long_trials_course_qa.gd` runs all three courses
for each mode through real launch and advance, plus a high-power failure.
The regular advanced QA exercises all five advanced trials.

## Precision and arena follow-up
Bowling now plays five progressive racks, Curling five stones per side
(ten physical throws), Ring Toss eight increasingly demanding targets, and
Avalanche Artist five longer cascade stages. Golf preserves its full
18-hole campaign and physical stroke rules while receiving a landscaped
backdrop. Bowl/Curling gain seating tiers; Ring/Artist gain a complete
architectural sports hall and visual-only perimeter dressing; the long
outdoor courses use existing scanned boulder/pine assets with Web-specific
mesh reductions. All extra scenery is non-colliding with the legal playfield.
No old short-course or short-session advanced record is overwritten.

Final comprehensive results on actual headless Jolt physics:
- Advanced Trials 159/159 assertions and all 5 independent causal trace validators.
- Bowling/Curling 60/60 assertions and both independent trace validators:
  real 8 Bowling throws (two strikes, one spare) across five racks and
  10-throw Curling match plus an additional real 100-point center-ring test.
- Focused long-course 47/47 assertions and two independent trace validators
  on the long-track checkpoint. The final comprehensive rerun also verified
  all three Speed stages and Derby normal/safety-stop behavior.

## Visual QA correction
Real native Compatibility captures exposed floating roadside meshes, overbright
surfaces, repeated distant tile detail and obstructive launch controls while
running. The corrective pass uses the exact shared shoulder-height equation
for all rock/tree anchors, continuous distant terrain, a scanned-material
shader with blended and distance-faded texture detail, photographed-cloud sky
with filled lower hemisphere and calibrated fog/light. Running controls
collapse, leaving a compact status strip and measured progress bar. No
collision, trajectory or scoring changes. Focused all-course rerun: 47/47
assertions and both causal trace validators. Actual software Compatibility
stage-three capture traversed 204m / 11.83s / 91.09km/h (Speed) and
60m / 7.43s / 33.40km/h (Derby). Hardware-GPU visual acceptance remains pending.

Final all-mode visual inspection included real Bowling strike, Curling
center-ring, landed Ring Toss, Golf one-shot green, Artist cascade, and
Speed/Derby running captures. The subsequent cosmetic follow-up reduced
Compatibility overexposure in both precision venues, uses existing concrete
floor material in Ring/Artist, actual textured wood and scanned crate/barrel
meshes fitted to unchanged physics shapes, and the outdoor scan material in
Golf. Actual full regression after that follow-up: 159/159 advanced and 60/60
precision assertions with all seven independent trace validators. The
all-seven native visual board precedes this last lighting/material adjustment;
the last adjustment's exact visuals still need native/hardware review.

## Kilometre-scale expedition pass (course revision 3)
Speed Demon now has 1.2/1.95/2.8 km horizontal stages, 14/21/30 varied
ordered swept gates and seven named sectors. Derby has .65/1.05/1.5 km
horizontal stages and six sectors. Separate EXPEDITION local record sections
preserve previous LONG COURSE results. Both use actual indexed 2m geometry
in bounded 160m static mesh tiles with identical render/collision triangles.
Physically varied gradients, curved banks and off-axis terrain ribs keep
open edges rather than rails; no velocity injection or steering. Different
stage-specific scanned surface blends, wider shoulders, irregular scenic
markers and grove spacing provide differentiated settings. The measured
HUD reports actual km and sector and keeps the central pause/menu unobscured.

Actual uninterrupted Jolt course QA 65/65:
- Speed 1256.86m/65.60s/80.85km/h, 14/14 gates.
- Speed 2050.50m/78.28s/106.04km/h, 21/21 gates.
- Speed 2964.60m/91.57s/129.35km/h, 30/30 gates; complete.
- Derby 664.53m/151.80s/97 spins, safe finish.
- Derby 1072.74m/234.26s, safe finish.
- Derby 1535.48m/323.15s/224 spins, safe finish; complete.
- Derby high-power 14m/s actual safety stop at 0.9833s, no successful finish.
All seven uninterrupted real launches across the two focused scenes
were terminal and both independent causal trace validators passed.
Actual elapsed is simulation time; no wall-clock/GPU performance claim.

Final combined regression exposed one genuine design issue: a 30° launch
could settle back into a broad physical bank before the first distant gate.
An actual visible early timing portal at x=12m, with progressively narrower
5.5/5.1/4.7m half widths, now verifies launch bearing before recovery.
The total gate counts remain14/21/30; the failed 30° run physically missed
at 17.98m path, 1.89s, lateral6.837m and correctly offered same-stage retry.
Final comprehensive tests: advanced159/159, Bowling/Curling60/60,
universal mode navigation72/72. All five advanced and both precision
causal trace validators passed. Actual final Speed finishes at
1256.93/2050.60/2964.82m with all14/21/30 gates.
