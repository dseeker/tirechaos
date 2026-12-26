# Standalone mode tire selection (WIP)
The former modes used fixed modeled tires regardless of earned career
roster. Bowling used a 20kg .4m-radius cylinder, Curling 10kg; Derby used
a 30kg 1.05m crash-dummy wheel, Ring 8kg .75m ring, Golf/Artist 20kg
.4m wheel, and Speed 20kg stage-specific synthesized .50/.62/.75m
wheels. Creator had only the older ten engineering reference TireSpec
entries. The new selector reads the player's existing career entitlement
without writing or awarding anything; all 15 class entries are visible,
locked choices disabled, and default explicitly labeled calibrated
challenge equipment remains available with its original physical rules.

Normal unlocked tires play with their actual reference radius, width,
mass, approximate annular inertia and corresponding genuine hollow
CareerTireArt mesh/material (not a visual substitution). Bowling/Curling
keep their surface-specific grip, real pins and ring/stone scoring;
Advanced Trials maintain their actual launch, contacts and scoring.
Tire-specific local best records are separated from legacy calibrated
records for Advanced Trials. A mixed tire run retains live points but
does not overwrite either local best; `--dev-trial-tires` or
`--dev-all-tires` enables all 15 entries for explicitly recordless
developer play; capture mode is also recordless. No career progression
grant or profile write. Bowling/Curling have match scores, not persistent
local best. Creator remains recordless, and existing legacy sandbox
reference tires stay playable; the dedicated technical Lab has its
explicit reference tire selector because its soft-body tuning is a
separate experimental system. Free Explore already independently
exposes all 15 and is recordless by design.

Ring Toss checks the actual bead radius against the current pole cap,
and restricts platform-incompatible radius/width. A later stage can
reject a previously compatible tire; the player must choose a compatible
new tire or calibrated challenge wheel in AIM, never silently rescale
the physical tire. Derby requires enough actual open bore and width
for the existing crash-dummy harness; only compatible large career
wheels are selectable. It keeps the translucent mannequin-visualization
material and uses the actual selected geometry and compound open collider.
Speed and Golf use the actual radius when checking height clearance,
while original calibrated challenge gates are unchanged. During an actual
run the selector cannot substitute a tire.

Bowling/Curling and all five Advanced Trials now enter every shot at
minimum launch power, angle and offset zero. Ring loft starts at its
minimum too, not the previously favorable solution. Existing keyboard
bindings and deterministic backing sliders still function, but the
optional shared `GolfTimingHUD` replaces visible launch sliders when
present: explicit manual aim, power charge/release, offset, and a
separate numeric ring-loft control. No auto-launch or auto-aim; old
QA scripts use explicit input (camera QA now explicitly sets its speed).
Creator starts at minimum 2m/s with neutral heading.

Avalanche main pooled Storm arena remains the calibrated stock mix of
three sizes (.32/.4/.48m radii) in this isolated change, by coordination
with its terrain owner. Large 4m-diameter tires cannot safely be put into
the present 1.65m row /1.62m lane spacing. A separately validated
recordless compatible class selector remains a follow-up; no Avalanche
terrain/pool/record source changed here.

Actual isolated headless mode QA 40/40: fresh locked choices rejected,
DEV exactly15 available and recordless; class/mixed record guard,
actual Bowling/Curling/three short Advanced scenes and Creator launch
through input with correct mass, radius, width and inertia, actual Jolt
motion, no changing tire during run, ring later-stage bore rejection
and true Derby/Speed body creation on their shared runtime helper.
No full kilometer-course trial, no real new custom-run completion,
native widget appearance or exact stable release claim. Shared timing
widget itself is delivered separately and needs combined UI validation.

Follow-up actual normal-eligibility record proof: fresh isolated userdata
with a valid qualifying-profile fixture (not the user's real profile).
Actual earned Heavy Truck selected in Avalanche Artist, ordinary power
9 input and real physical chain contact produced 16 chained targets,
1,310 points and normal settled result; persisted only to the per-class
`AVALANCHE ARTIST / EXTENDED / TIRE heavy_truck` key, leaving the legacy
calibrated key untouched. QA 6/6. Previewing an alternative class alone
does not invalidate the current record; launching a different class
does. Actual selected smaller Ring Toss tire must physically surround the
pole within its real bead-open clearance, not simply stop on the painted
legacy scoring disk. Updated isolated mode selector QA 41/41, no errors.

Final combined widget proof (Garage shared source6af141e, exact SHA256
e654d3e0f82b45965421e4e3285232fdad4d67da096b8a702ae78ce829ef7851):
actual Bowling and Ring user input integration11/11. Backing launch
sliders are hidden and cannot receive focus; actual game launch proceeds
only through selected manual settings or explicit hold/release. Meter
can pass its maximum without auto-fire. Real selected child-bike body
moves after explicit release. Actual low-power trial audit initially
found that minimum neutral Golf and Artist still physically solved
their opening challenges; neutral input was not the underlying cause,
the straight authored objective alignment was. Golf now places actual
greens on alternating lateral offsets (opening +2.6m); Artist moves the
actual domino starter and all associated cascade components to alternating
lateral offsets (opening +1.35m). No artificial rejection or score
inflation: actual minimum neutral user shots versus deliberately
selected user controls, 20/20: Bowling 0→10 pins/300; Curling 0→100;
Ring 0→100; Golf 0→125 at deliberately chosen angle/power; Artist
0→14 actual objects/1,090 points and chain depth14. The new physical
Golf/Artist geometry uses an AIM REVISION 2 record namespace, preserving
historical calibrated and per-tire records instead of comparing different
layouts. Escape and F8 now belong solely to persistent ModeNavigation;
no local direct fallback to the legacy campaign. Footer labels align.

Full short-mode progression exposed a late off-axis green approach
obstructed by its old same-side bunker and ramp group. Repositioned
late groups at least 7.5m upstream of the green, with the final group
on the alternate fairway half. Hazard counts, real obstacles,
physical contact, penalty and score equations remain intact. Actual
all-18 Golf progression passed with 21 explicitly aimed/charged shots
and 22 strokes (including real penalties/hazard avoidance); all five
Artist stages also passed, actual chain depth14–26 and cumulative
8,020 earned points. Full short-course QA 7/7. This is scripted
ordinary player-input QA, not an automatic winning feature.

Additional actual mode audit: existing full Bowling/Curling test 60/60,
physical five-rack match including a real spare, and all ten two-player
Curling throws including displacement and final ring-based scores. Ring
Toss eight ordinary attempts 18/18 progression assertions, with actual
landings in stages1,2,6 and five genuine misses (continued late-stage
solvability work required, not eight guaranteed lands). Actual mouse
viewport event regression uses logical canvas1600×900 at physical
1280×720 and confirms a 11.25m/s Bowling setting, then clicking the
actual SET POWER button requests one physical launch. No direct signal
emission in the pointer test. Logical-canvas clipping in an older
capture harness cannot be used to claim a missing mouse target.

Follow-up genuine Ring proof: five previously missed late stages each
physically landed after a second ordinary timed shot, no changes to
course or scoring. A slight explicit power adjustment informed by those
actual experiments enabled one consecutive eight-stage physical game
with 8/8 real grounded rings, chain combo1–8 and total3,600 earned
points, 18/18 progression assertions. The game has no learned settings
or assistance: these are test inputs, each starts at minimum neutral.
