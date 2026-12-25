# Tire Trials / Chaos Creator prototype QA

Godot 4.8, Jolt Physics at 120 Hz, desktop Forward+. Independent playable modes;
they do not edit the campaign or its controls. Open scenes directly or from
the integrated mode hub. Escape returns to the campaign.

## Tire Bowling — `res://scenes/tire_bowling.tscn`
Three progressively harder racks. Ten dynamic rigid pins in a scaled triangular
formation; the latter racks physically move before release. Aim, power and
start position are chosen before the roll. Tire collision, pin-to-pin chain
reactions, fall/displacement tests and one score per actual pin. Each knocked
pin scores 10; a first-roll strike gets +200 and a real second-roll spare +100.
No script fabricates strikes, spares or target motion after launch. A roll
settles before scoring; standing pins remain for the spare throw.

## Tire Curling — `res://scenes/tire_curling.tscn`
Two-player local hot-seat, three physical open tire carcasses each. Flat tires
slide across low-friction ice with friction/damping and collide with preceding
stones. The four precisely matched house radii score 10/20/50/100 points based on
actual stone centres. Scores recompute from all remaining stones after every
turn; a new stone may displace an opponent. Match winner after six shots.
Online multiplayer not implemented. Both trials have shared HUD, launch controls,
camera and procedural non-musical Foley.

## Chaos Creator — `res://scenes/chaos_creator.tscn`
Editable hill drop and surface roughness rebuild the real terrain mesh and
collider. Click to place crate/barrel/boulder/ramp (dynamic props or fixed
hazards), reset prop positions or clear. Unlimited successive launches, all
types in the current TireSpec roster selectable; current sandbox uses their
rigid mass, radius, friction, bounce and damping. Garage-specific special
powers are not simulated here yet. There is one live tire at a time; the
Avalanche mode is the dedicated many-tire experience. Launch heading/power are
initial conditions, no mid-flight steering. After a run, the physical props
remain where displaced. A portable bounded versioned layout code stores hill
settings and original object placements; paste another code to import it.
No accounts, backend, online sharing, per-vertex terrain sculpting, or
arbitrary object import yet. Code parsing accepts only supported numeric
parameters and at most 100 objects; invalid input leaves current layout intact.

## Actual validation
* 44 trial assertions, no failures. Natural 12 m/s rolls gained two strikes;
  an actual 9-pin shot then an aimed spare scored 110 more. Final bowling score
  800. 43 measured rigid contacts recorded; one score per pin verified.
* Six physical curling shots completed a two-player match. A real blocking
  collision displaced the earlier tire into the 50-point ring; independently,
  a 7.25 m/s release settled 3.9 cm from centre for 100 points. Final scores
  independently reconstructed from logged stone positions.
* 21 creator assertions, no failures. Terrain collider changed with height,
  four physical props placed, bad layouts refused, restored valid layout,
  actual rolling tire collided with a crate and displaced it more than 25 m,
  repeated launch selected different garage mass, layout unchanged by impacts.
* Native Vulkan Forward+ software rendered actual bowling launch, contact,
  strike, and curling house. Screenshots were inspected at 1280×720. The
  rendered UI and visual models are MVP art, not final AAA polish. Six
  ObjectDB warnings at native exit, as in other game scenes; not a GPU
  performance benchmark. Audio mechanics reused existing Foley, not
  speaker-auditioned.

Run the exact tests (fresh trace paths):
```bash
godot --headless --path . --fixed-fps 120 --script tests/tire_trials.gd -- --trace=/tmp/trials.jsonl
python tests/validate_tire_trials_trace.py /tmp/trials.jsonl /tmp/trials.session02.jsonl
godot --headless --path . --fixed-fps 120 --script tests/chaos_creator.gd -- --trace=/tmp/creator.jsonl
godot --path . --fixed-fps 120 --script tests/tire_trials_views.gd -- --capture-dir=/tmp/trials-views
```

Remaining five original trials — Dizzy Derby, Ring Toss Extreme, Tire Golf,
Avalanche Artist, Speed Demon — are not claimed complete.
