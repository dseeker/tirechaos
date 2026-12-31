# Irish opening physical contact forensic QA (held)

The exact full composite `cce94a0` rolling-positive natural 12m/s default route stopped before x34 despite stock/explicit-negative variants reaching x339m. The earlier real starter initial layout trace matched all 67 accepted early source records (x≤32) exactly, but the first ground contact diverged laterally near z=0 and the same first carton at 0.8 seconds gave very different post-contact velocities. No sole cause is claimed: actual compound shape/BVH order cannot be observed directly merely from source and ray/solver evidence.

This separate optional flat-carton source review changes physical dimensions/mass/material in early authored light cardboard packs, never a tire force or scoring decision. The starter low folded pack is .44×.07×.68m, .08kg, friction .36, bounce .015; old standard .44×.16×.68m 180g boxes remain outside its authored area and in stock/negative. Actual body center lowers to preserve the original bottom seat. Existing solver impulse/yield floors, actual panel momentum and energy accounting are unchanged. Any missing genuine contact is a failed result, not a bypass.

## Actual forensic arms

Run `res://tests/irish_starter_contact_forensic_qa.gd` on the held exact reviewed runtime in separate disposable fresh HOME/XDG directories with `IRISH_FORENSIC_QA_ISOLATED=1` and an XDG_DATA_HOME containing `irish-forensic-qa`. Use the same previously reviewed composite feature flags in each arm, omitting the rolling and flat options from the common flags. Select:

- stock: neither optional feature
- rolling: `--irish-rolling-meadows`
- flat: `--irish-starter-flat-cartons`
- both: both positive flags
- negative: both positive and both explicit negative flags, negative wins

Pass `--starter-forensic-arm=<arm>`, `--trace=<absolute arm directory>/trace.jsonl --trace-stride=1`; run at actual `--fixed-fps 120`, log and exit under `raw/<arm>/run.log` and `exit`. Artifact raw captures complete initial actual triangle face hashes, all opening physical light-carton body/shape transforms and resources, fixed geometry rays on both sides of z=0, one real ordinary untouched 12m/s default release, every one of the first 144 actual physical solver samples, available PhysicsServer direct-state contact records as read-only data, the first genuinely scored actual direct manifold on B0-STARTER-02, and fragment momentum/energy. The actual solver direct state may be unavailable to a SceneTree observer; no invented fallback.

The independent verifier reports actual local physical face subset parity vs changed full collision tile/BVH input geometry, actual shape ordering, early target identity/pose/body/scene order parity, fixed-ray normal differences, first actual motion divergence and available actual contact manifold identity. This can rule out a local geometry difference or identify one, but cannot prove internal Jolt shape traversal order. The full opening comparison is ordered physical triangle faces where all world vertices lie x−20..32,z−16..16, not observed trajectory points.

```bash
python3 godot/tools/verify_irish_starter_contact_forensic.py "$ABS_RAW" --output "$ABS_RAW/forensic.json"
```

Mechanics are strict. The independent experience verdict requires that flat geometry with rolling ON reduces measured upward rebound and improves actual horizontal retention vs rolling ON without flat geometry, with ≥60% horizontal retention and upward speed ≤40% of incoming horizontal speed for the same first real target. To enforce this separate verdict use `--require-improvement`. Do not bypass first genuine hit, geometry seating, or actual contact budget if RED. The earlier real 10s seven-heading gates and the longer natural-run QA remain mandatory separately. The extended fixture is included as QA-only part of this source child, see `IRISH-EXTENDED-NATURAL-RUN-QA.md`. This forensic witness is not a native raster, marketing or release gate.
