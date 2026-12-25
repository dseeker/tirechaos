# Five advanced Tire Trials

Godot 4.8, Jolt Physics 120 Hz, desktop Forward+. Five independent playable
scenes join Bowling and Curling to cover all seven original Trial concepts at
mechanics MVP level. The campaign mode hub has 11 actual entries, scroll and
keyboard focus, including the F12 global-settings hint.

## Verified mechanics
* **Dizzy Derby** (`scenes/dizzy_derby.tscn`): three downhill challenges.
  Translucent tire carcass with 24 convex collision segments leaves a real bore.
  Seven stylized foam crash dummy rigid bodies use one axle harness and six
  additional articulated pin joints. Spins integrate measured axle rotation,
  ride intensity increases with physical angular rate/contact, and the 75%
  safety cutoff freezes the trial, with no simulation or depiction of
  unconsciousness/injury. Natural 9 m/s launch measured five complete spins;
  dummy limbs moved relative to torso and all stayed harnessed/finite; natural
  14 m/s third run yielded an actual safety stop at 75.6% with five spins.
* **Ring Toss Extreme** (`scenes/ring_toss.tscn`): five progressive attempts,
  aim/power/loft/offset, a genuine open rigid carcass (24 compound convex
  segments), real physical moving pole, progressively narrower aperture target,
  and measured settled center/flatness/clearance scoring. The ring's plane is
  stabilized horizontally (no homing or scripted landing). Consecutive
  actual successes multiply points. In QA, one physical toss stopped 0.039 m
  from the first pole centre, then an aimed toss at a moving second pole scored
  2×; three deliberate off-angle misses earned zero.
* **Tire Golf** (`scenes/tire_golf.tscn`): 18 generated increasingly complex
  holes, editable launch, new shots from the actual physical lie, par/total
  strokes, side sand traps, obstacles and bounce ramps. Out-of-course/side trap
  incurs one penalty stroke and returns to prior lie. All 18 cleared through
  real shots; deliberate outside shot got +1 penalty, final 20 strokes versus
  par 54, 2,650 points. No scripted movement toward target or artificially
  scored hit.
* **Avalanche Artist** (`scenes/avalanche_artist.tscn`): three one-tire
  domino/barrel/crate challenges. Actual rigid contacts make a propagation
  graph; objects must fall or displace before scoring and propagate to
  adjacent objects. Logs retain each genuine contact edge, unique object,
  parent and chain depth. A single physical tire direct hit caused 14
  distinct topples in each test, deepest chain 14, 1,090 points per run.
* **Speed Demon** (`scenes/speed_demon.tscn`): three physically narrow
  downhill courses, decreasing width, swept ordered checkpoint tests,
  real elapsed time, off-line failure and retry. Real natural runs cleared
  3/4/5 checkpoints in 4.03/4.50/5.20 seconds. Local course-specific best
  times and local best score persist to ConfigFile.

Common HUD, initial launch power and angle, keyboard/mouse controls,
chase/result camera, local records and existing spatial Foley. No mid-flight
steering. All physical scores come from actual measured body state.

## QA
* 135 advanced-mode assertions, **0 failures**; five independent complete
  JSONL sessions validated by contact graph, unique scored items, sequence,
  finite state, actual target position, checkpoint gate and points ledger.
* 34 mode hub assertions, **0 failures**; opened all 10 standalone scenes and
  restored campaign after each, no missing scene paths.
* Original brief remaining gaps: all seven trials now playable at MVP, not
  AAA-production finished. Derby uses safe cartoon foam dummy rather than
  realistic injured person. Ring Toss keeps horizontal toss stabilization.
  Golf has generated 18 holes and physical ramps/traps, but no additional
  trick-shot score class. Artist domino/barrel/crate networks are early
  cascade levels; elaborate devices, more mechanisms and authored Rube
  Goldberg content remain work. Speed Demon local course times only;
  online global leaderboard/backend not connected. Art, animation polish,
  more courses and audio audition remain. No network services or purchases.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --fixed-fps 120 --script tests/advanced_trials.gd -- --trace=/tmp/advanced.jsonl
python tests/validate_advanced_trials.py /tmp/advanced*.jsonl
godot --headless --path . --fixed-fps 120 --script tests/mode_hub_qa.gd -- --capture-mode --low-quality --trace=/tmp/hub.jsonl
godot --path . --fixed-fps 120 --script tests/advanced_trials_views.gd -- --capture-dir=/tmp/advanced-views
```

## Native view inspection
Native software Vulkan Forward+ produced real 1280×720 frames of articulated
Derby dummy in the transparent rolling tire, the actual successful ring
surrounding the pole, Golf green arrival, actual domino cascade and the tire
passing a Speed Demon checkpoint. These are inspection-camera game frames;
none of the positions, contact states or scores were staged. The first
visual review found the golf goal marker partly clipped into the slope.
Follow-up conforms its painted surface to exact terrain triangles and
refreshes live chain/checkpoint HUD at the physics event itself. Regression:
135/135 advanced assertions and all five JSONL invariants passed again.
Representative visual assets are intentionally mechanics MVP; proper art
production and real-GPU benchmarks are still outstanding.
