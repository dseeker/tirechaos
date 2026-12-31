# Extended natural Irish descent QA (held; no runtime modifications)

The original 10-second first-run gameplay gate remains mandatory and unchanged. This **separate diagnostic** samples three natural launch headings: −25°, 0°, +25° in untouched child-bike clean career, for at most 75 nominal solver seconds (9,000 ticks at 120 Hz) or its first genuine terminal result. Game time and runner wall clock are recorded separately. It never waits for or forces an artificial extra launch. Each route starts in its own empty disposable profile. Optional high-power arm selects the actual existing visible power slider maximum, **only if** it is above the default 12 m/s. No tire teleport, position override, fabricated trajectory, steering, forced collision or score calls.

## Exact run instructions for the final reviewed composite

For each arm/power/heading create a distinct directory and fresh HOME/XDG directories. Record `run.log`, `trace.jsonl`, and integer exit code `exit` under `raw/<arm>/<power>/h<heading>/`. Pass the same existing feature flags for all comparison arms except the new rolling-meadow flag. Positive uses `--irish-rolling-meadows --irish-starter-flat-cartons`; stock omits both; negative provides both positive and both explicit negative flags. Existing flags must follow the actual final candidate source and saved preferences. The fixture checks actual profile activation, stock 12m/s default, legal player controls, actual career mode, no Sandbox, one actual launch, and legitimate natural terminal result.

```bash
# From exact composite root after actual Godot editor import.
d="$ABS_RAW/positive/default/h0"
profile="$RUNNER_TEMP/irish-extended-qa-positive-default-h0"
mkdir -p "$d" "$profile"/{home,data,config,cache,runtime,state}
IRISH_EXTENDED_QA_ISOLATED=1 HOME="$profile/home" \
XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" \
XDG_CACHE_HOME="$profile/cache" XDG_RUNTIME_DIR="$profile/runtime" \
XDG_STATE_HOME="$profile/state" \
godot --headless --path godot --fixed-fps 120 \
  --script res://tests/irish_extended_natural_run_qa.gd -- \
  --v04-world-preview --irish-rolling-meadows \
  --extended-arm=positive --extended-power=default --extended-heading=0 \
  --trace="$d/trace.jsonl" --trace-stride=12 > "$d/run.log" 2>&1
rc=$?; printf '%s\n' "$rc" > "$d/exit"
# Repeat −25 and +25; optional independent --extended-power=high.
python3 godot/tools/verify_irish_extended_natural_run.py "$ABS_RAW" \
  --arms positive --powers default --output "$ABS_RAW/report.json"
```

For baseline comparison use `--arms stock positive negative --powers default high` when all 18 independently launched routes exist. Do not mix arbitrary flags or overwrite raw evidence. `--require-roller-coaster` is optional **experience acceptance**, stricter than mechanics: at least one actual positive route has supported uphill and downhill episodes, at least two signed grade transitions, and both undisturbed uphill deceleration and downhill acceleration. This is measured correlation, not a claim that gravity is the sole source of motion. A genuine natural stop may precede the horizon and is reported as actual route coverage; it is not replayed or silently disregarded. Missing uphill response is an experience gap, not grounds for fake motion.

## Witness interpretation

Every 12 real solver ticks, read actual tire position, velocity, angular velocity, support via the existing terrain body in the contact monitor, and cast a short **read-only** ray against the actual collision layer and accept only the actual terrain StaticBody3D. A ray hitting any other body or no body is a missing physical normal; it is never substituted with analytical height. Record collision height/profile normal separately and compare physical ray height. Signed grade is derived from the ray's horizontal projection on the tire's current horizontal travel direction, positive = uphill. Episode threshold ±3.5% and >=0.6 solver seconds; no unsupported or at-rest point is admitted. Filter out nearby actual impact/water trace events when reporting simple undisturbed speed response. Physical samples retain route progress, endpoint spread, source coverage beyond x34 and all actual turn/stop/hit evidence.

Water cell membership is separate from the game's actual wet flag and `water_entry` trace. No water contact is required in any trajectory; a dry route remains valid and is reported as such. Score and unique hit IDs come only from existing gameplay. The verifier rejects incomplete trace boundaries, fabricated hits, second launches, impossible discontinuities, unstable terminal states and source metric inconsistencies. Explicit stock/negative comparisons require exact sampled physical/grade/wet/score/save parity; actual positive vs stock same-heading comparisons report observed endpoint, path, grade and water differences.

The fixture makes a bounded natural gameplay claim only. It cannot certify unsampled whole-map geometry, scenic quality, or native GPU screenshots; static terrain QA and actual visual captures remain separately mandatory. The held candidate has no workflow activation, no runtime changes, and no new public release.

Exact early-relief + flat composite variant checks the actual flat feature policy alongside rolling, with all original mechanics/experience gates unchanged. Compare only simultaneous positives vs both absent/negative.\n