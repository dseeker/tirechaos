# Full campaign release gate

The native registry has grown from 85 to well over 239 suites. Serializing
all native tests and Web export under one 90-minute job puts complete
coverage at risk as long mountain playtests multiply. The production gate
runs **all** registered suites, once each, in four deterministic partitions:

```sh
python3 godot/tests/run_campaign_qa.py --out /tmp/qa-s1 --jobs 3 --shard 1/4
# Repeat for 2/4, 3/4, and 4/4 in their own clean output folders.
```

Each independent runner imports the exact checkout, uses isolated saves per
suite, retains existing fixture flags and trace validators, and writes a
schema-2 manifest with observed Git HEAD, a digest of every registry
argument/validator, actual assertion counts, trace validation counts and
suite names. Round-robin partitioning spreads adjacent heavy stages
across runners. No local `--only` run qualifies as a full CI shard.

The build job requires all four matrix jobs to succeed, downloads each
manifest, and independently checks the exact commit, registry digest,
unique and complete shard count, complete per-shard ordered name list,
positive assertions, nonnegative validations, genuine pass status, and
totals. Missing, stale, duplicated, failed, malformed, or partial
manifests fail closed. Explicit `FAIL` output cannot be mistaken for
success even if a test accidentally returns exit zero.

The Web build and real WebGL playtest then run as usual. Native Windows,
Linux and Apple Silicon packaging require the verified native registry and
WebGL check. Both Pages and versioned releases require native, browser
and all three platform package gates; no publication from staging or a
failed package job. The existing macOS check is package/architecture
verification, not an actual Mac launch.

## Evidence

- `godot-native-qa-shard-{1,2,3,4}-attempt-N`: raw native log/trace/validation files
  and summary, retained seven days; uploaded even on a failed shard.
- `godot-native-qa-summary-{1,2,3,4}`: standalone manifests for successful
  shards; all required before browser build. On a retry of the same
  workflow run, only that shard’s successful manifest is replaced; raw
  attempt logs stay retained.
- `godot-browser-evidence-attempt-N`: raw per-attempt WebGL evidence.
- `godot-qa-evidence`: merged exact-commit summary, source manifests and
  actual browser QA evidence.
- Windows/Linux/Mac build artifacts remain separate and missing artifacts
  are gate failures. Permanent release assets retain existing SHA256SUMS.

`python3 godot/tests/test_campaign_shards.py` exercises partition coverage
and failure injection with deliberately fabricated metadata only. It never
produces or claims actual gameplay evidence. A real complete Actions run
is still required before shipping.
