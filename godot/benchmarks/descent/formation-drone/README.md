# Dedicated manual formation drone

Use C to select the dedicated formation drone. In Avalanche it is the first
manual camera after default chase; in Descent it follows manual chase.
In Tire Lab it follows overhead. Bowling, Curling, all five advanced trials,
and Chaos Creator toggle the original camera / formation with C.

One shared controller follows the actual physical subject in a continuous
14-second orbit with separate distance and elevation cycles, filtered
heading and orientation, bounded motion and terrain line-of-sight queries.
It varies close/wide, ahead/behind and high/low while keeping the tire
framed. A recycle or subject replacement cannot teleport the drone.
In Avalanche it holds one real tire until unavailable and then selects a
nearby actual active tire, never an impact location. Normal cinematic
impact cameras remain available in Descent's director mode, but manual
formation suppresses new automatic impact/water slow-motion and interrupts
a running wildlife orbit only on explicit manual camera selection.
Explicit player slow powers remain in force. Scores, contacts, impulses,
particles, audio and tire dynamics are independent of the camera.

Reproduce:

    godot --headless --fixed-fps 120 --path . --script res://tests/formation_modes_qa.gd -- --capture-mode --low-quality --capture-stage=0
    godot --headless --fixed-fps 120 --path . --script res://tests/avalanche_camera_qa.gd -- --trace=/tmp/formation-storm.jsonl
    python tests/validate_avalanche_trace.py /tmp/formation-storm.jsonl

47 mode assertions and 13 Storm assertions passed. Actual Descent run
has 627/627 framed formation frames, one scored impact, score 276 and no
automatic impact slow-motion. Lab 250/250 framed; eight distinct Trials
and Creator launches each 200/200 framed. In a real 100-tire dump,
1800/1800 formation samples retained the real selected tire, front +6.45m
and behind -29.29m, elevation 13.56–50.96°, radius 5.94–41.89m and maximum
actual camera step .212m at 120Hz. Twenty-five hits occurred during
manual view interval and final score remains 4242, exactly matching the
stable default chase regression. Causal score trace validation passed.
These are real physics and camera projection checks, not GPU benchmarks.
