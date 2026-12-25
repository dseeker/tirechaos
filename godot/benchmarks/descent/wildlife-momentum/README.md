# Finite-mass animal contacts and four-second live impact orbit

Godot 4.8/Jolt, 120 Hz, staged local initial approach then real Collider
body-entered contact, no injected scores/forced post-impact launch. Original
(tire) and calibrated gameplay animal masses are used (not a claim of literal
adult-breed weights).

The initial AnimatableBody animal proxy is disabled once scored. The
two-body impulse replaces its infinite-mass contact response: for tire and
animal masses m₁,m₂, contact normal n derived from the oriented body proxy,
closing normal speed c=(v₁-v₂)·n and restitution e=0.38, the impulse on
the animal is J=n(1+e)c/(1/m₁+1/m₂). The tire loses J/m₁ and the articulated
animal aggregate gains J/m₂. Animal gait velocity is included. This preserves
linear momentum and tangential tire velocity, dissipates kinetic energy, and
reverses relative normal velocity. A small elevation component reflects
contact below/above the animal center and is part of the paired impulse—not
an independently added lift. Localized contact distributes momentum and
applies a torque to the nearest ragdoll capsule. Terrain, friction, gravity
and Jolt constraints govern subsequent motion. Head-on collision with a much
heavier cow can naturally stop the tire; it is not guaranteed to continue
through every crash, whereas glancing and light-target hits retain momentum.

98 assertions passed in five actual tire impacts. Representative measured
results (displacement measured along impulse after 1.5 unscaled seconds):

| Actual staged contact | Tire mass | Animal mass | Closing normal m/s | Impulse N·s | Animal Δv m/s | COM displacement m | Tire normal speed after m/s |
|---|---:|---:|---:|---:|---:|---:|---:|
| Standard → cow | 20 | 260 | 13.72 | 351.74 | 1.35 | 0.370 | -3.86 |
| Monster → cow | 50 | 260 | 13.79 | 797.86 | 3.07 | 1.075 | -2.17 |
| Standard ← pig (opposite heading) | 20 | 100 | 12.22 | 281.09 | 2.81 | 0.772 | -1.83 |
| Standard → fox (17 m/s staged speed, angled) | 20 | 7 | 15.15 | 108.43 | 15.49 | 3.963 | 9.73 |
| Monster → cow (glancing face) | 50 | 260 | 5.41 | 312.92 | 1.20 | 0.415 | -0.85 |

In the final angled Monster/cow test the tire retained 7.70 m/s on orbit
exit; it then naturally traveled another 6.96 m downhill (7.66 m path) at
7.19 m/s, without changing velocity artificially. Lighter fox contact
continued another 1.10 m downhill at 2.25 m/s after orbit. Glancing
momentum preserved exactly in all five tests. Head-on rebounds may settle,
which is expected physically. Both impact directions and masses tested.

Camera continuously orbits real ragdoll center and nearby tire for exactly
4.0 unscaled seconds at 0.3x. Physics continues for roughly 1.2 simulated
seconds; tire and animal move throughout. No direct camera script overrides,
body freezing or forced tire relaunch. Normal chase shot and normal time
scale resume; pause halts orbit clock and tire. Camera goes back to chase
even when tire later stops. Replay still records real bone and camera poses.

Regression: 34 ragdoll + 52 campaign (all six stages) + 29 living-world +
78 playtest + 13 extreme assertions passed. Extreme test preserves all
Swiss, Everest and lava checks and confirms visible finite animal recovery,
disabled scoring collider, released Jolt bodies and no repeat score on a
second actual local approach to the same recovered cow. JSONL checks verify
mass-dependent coupled impulse, total momentum and bone aggregate, energy,
relative separation and orbit durations to numerical tolerance.

Use headless inspector with:
```sh
godot --headless --path . --fixed-fps 120 --script tests/descent_wildlife_momentum.gd -- --capture-mode --low-quality --trace=/tmp/wildlife-momentum.jsonl
python tests/validate_wildlife_momentum.py /tmp/wildlife-momentum.jsonl --minimum 5
```

A native live-orbit capture harness is supplied in
tests/descent_wildlife_momentum_view.gd; full native render not attempted
during concurrent software-render workload. The earlier ragdoll inspection
frames remain prior-version views, not evidence of this new coupled shot.
