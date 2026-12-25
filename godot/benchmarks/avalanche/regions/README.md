# Avalanche regional expansion

Godot 4.8/Jolt, 120 Hz. This increment replaces the industrial-only MVP with
the five environments named in the original Tire Storm specification, all
reachable in the planner's map selector. No change to campaign camera,
campaign physics or shared UI components.

| Region | Actual gameplay surface | Regional hazards | Example |
|---|---|---|---|
| Factory Meltdown | Original industrial slope and flat yard | Front-row game-pulse barrels, real crate breakage | 31 sites, budget 98 |
| Urban Sprawl | Street texture and continuous physical decline | Six raised static medians physically deflect tires | 26 sites, budget 96 |
| Mountain Pass | Actual undulating triangulated terrain | Nine boulder colliders, high-side rough-surface damping | 23 sites, budget 90 |
| Beach Bonanza | Actual rolling sand-dune terrain | Five small rocky obstacles; outer wet shoreline drag | 27 sites, budget 90 |
| Cosmic Chaos | Banked orbital deck, gravity scale 0.34 per body | Seven deflectors, low-friction materials | 30 sites, budget 96 |

Non-factory regions use an actual generated trimesh for both the visible
mesh and its Jolt collider. The example layouts differ, and map selection is
restricted to planning. Pool bodies are reused across map changes. The
regional hazards are actual static bodies, not proximity-only score volumes.
The wet and rough zones change actual rigid-body damping. Cosmic applies its
gravity factor to tires, targets and fragments without changing the project's
global gravity or the campaign.

**Release:** wave, dump, V-formation and rotating spiral. The spiral's
staggered rotating lane sequence still releases real pooled bodies.

**Demolition:** strong arcade barrel impacts create three physically
colliding fragments and an intentionally stylized bounded game energy
pulse. Affected bodies receive actual Jolt impulses; already-scored targets
cannot score again. Newly affected targets inherit the scored barrel's
causal depth, may create further bursts, and receive the existing chain
multiplier. The validator checks origin identities before crediting cascade
scores. Crate halves, dominoes and barrel fragments remain real rigid
bodies. Native feedback adds a brief ring/sparks and existing spatial Foley.
This is a fictional game mechanic, not a model of real-world explosions.

**Persistence:** separate versioned JSON layouts for each map; factory
v1 remains readable. Save is explicit and atomic, reload validates budget,
finite numeric coordinates, field bounds, duplicate spacing and map.
Every completed non-preview run atomically stores per-map/per-tire-count
last and best result, last and best layout, run count and earned local
achievement badges. A preview never overwrites the result history.
The planner displays personal best. There is no network upload.

## Eight natural headless releases

All eight exited 0 with **201 assertions, zero failures**. Eight separate
trace validators passed finite state, one-score-per-target, burst ancestry,
chain multiplier, score arithmetic, fragment count, actual hazard contacts,
release counts and persisted best score. No injected velocity or score.

| Scenario | Peak tires | Hits | Chain hits | Game pulses | Rigid fragments | Hazard tire contacts | Regional drag tires | Score |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Factory dump 100 | 100 | 31/31 | 15 | 2 | 12 | 0 | 0 | 4774 |
| Factory wave 100 | 100 | 31/31 | 18 | 2 | 12 | 0 | 0 | 5137 |
| Factory V 300 | 300 | 31/31 | 14 | 2 | 12 | 0 | 0 | 4713 |
| Factory dump 500 | 500 | 30/31 | 16 | 2 | 12 | 0 | 0 | 4303 |
| Urban dump 100 | 100 | 23/26 | 10 | 1 | 7 | 24 | 0 | 2754 |
| Mountain dump 100 | 100 | 12/23 | 6 | 1 | 5 | 15 | 35 | 840 |
| Beach spiral 100 | 100 | 23/27 | 7 | 1 | 3 | 5 | 31 | 2174 |
| Cosmic V 100 | 100 | 25/30 | 13 | 3 | 9 | 17 | 0 | 1530 |

500-tire factory run: 500 actual simultaneous peak tire bodies, 405 reached
the target field, 30 of 31 sites hit, 12 fragments, 2 game pulses, all
retained rigid poses finite. Shared cloud CPU test: 27.68 simulated seconds
in 21.52 wall seconds while several independent suites ran concurrently.
The measured game-script cost is not the solver or GPU time. This is
capacity verification, **not** a real-GPU 500-body FPS claim.

For isolated QA, use a temporary XDG_DATA_HOME; tests make real local
layout and result files:

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 120 --script tests/avalanche_regions_qa.gd -- --storm-map=3 --storm-pattern=3 --trace=/tmp/region.jsonl
python tests/validate_avalanche_trace.py /tmp/region.jsonl
```

All regional maps are at prototype art quality; the urban skyline,
mountain backdrops, beach water and orbital decor are stylized visuals.
The physical hazards, terrain and scoring are functional; material and
animation art polish, fuller target variety, factory machinery, genuine
water splash interaction in Avalanche, online leaderboard, share/export,
longer replay reconstruction, and local history browsing remain future
work. The previous benchmark README documents the earlier single-map MVP,
not the current feature matrix.

## Records restart regression

An additional two-round natural Urban 100-tire test destroys and recreates
the entire Avalanche scene between rounds. **12 extra assertions pass:**
map layouts are independent, first result saves a best and run count,
fresh scene recovers both, atomic overwrite increments the completed-run
count, personal best is monotonic, the other map's layout survives and no
result is invented for an unplayed region. Both session traces pass the
same score/physics validator. This brings region expansion and persistence
verification to **213 passed assertions** plus ten validated session traces.

## Native Forward+ rendering

A native software Vulkan Forward+ test at 960×540 rendered the four
new regional planning maps, then ran a natural Urban 100-tire dump through
the physically triggered barrel game pulse and results. Six screenshot
frames were inspected (not concept art). Native result: 23/26 hits,
15 chain hits, two barrel pulses, ten fragments, 22 hazard-contact tires,
score 4039. This differs legitimately from the headless input scheduling;
the native trace also passed the full score/physics validator. Capture
exited 0 with six pre-existing ObjectDB exit warnings. The native pulse
capture verifies the ring and rigid chain; final extra spark embellishment
is not separately native-rated. Software rendering took about 58 seconds
for 22.61 simulated seconds and is not interactive GPU performance evidence.

Use `tests/avalanche_regional_views.gd` with a real Vulkan display and
`--capture-dir=/tmp/storm-regional-views` to recreate geometry, planning,
real pulse impact and results frames.
