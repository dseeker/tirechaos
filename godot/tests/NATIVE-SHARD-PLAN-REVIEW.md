# Optional native QA shard distribution — review only

The normal runner and gate remain exactly round robin with the existing schema, actual source HEAD, same 273 suites, real assertion/trace requirements, fresh save directories, worker policy, timeouts, failure retention and gate totals. No workflow is changed. The optional checked-in v0.4.4 plan contains all 273 exact registered names once, with ordered shard sizes 67/69/68/69. It changes order and distribution only; the original suite tuple, arguments and validation policy are always resolved from the actual current registry.

Explicit future test invocation on all four independent runners:
```sh
python3 godot/tests/run_campaign_qa.py --out /tmp/qa-shard-1 --jobs 3 --shard 1/4 --shard-plan godot/tests/native-shard-plan-v044.json
python3 godot/tests/validate_campaign_shards.py --dir /tmp/exact-four-summaries --commit "$(git rev-parse HEAD)" --shards 4 --out /tmp/aggregate/summary.json --shard-plan godot/tests/native-shard-plan-v044.json
```
Run shards 2/4, 3/4 and 4/4 independently with fresh output. The same explicit file is mandatory at validation. Omit the option for the previous default. Missing, stale, oversized, malformed, incomplete or duplicate plan input, wrong workers, missing/mixed/different plan hashes, or reordered results all fail closed; an explicit bad plan never silently falls back. Any future registry digest change rejects this historical explicit plan while default CI remains valid.

Exact registry digest: de0fc8748bceeed1be1f8f1d8d408aff76f427b58ebb08e9e3ccc7b7fa4be6c3. Canonical plan SHA-256: 1df02b433f1780841a1eaa118476c68fdf7521651cbe9fe82b192d719b3d40bc. Reference source 15a0b5ebff14b8da39f59de5697b0ecbb8f35e71 and two actual successful native timing manifests (runs 52351605404 and 52358912996). Worst-of-two LPT predicts roughly 27–35% native critical-path reduction; this is **offline prediction, not actual speed**. Long-first schedule could change CPU/memory contention and legitimate timeouts, so the first explicitly authorized actual four-shard trial must preserve all existing gates and measure resource/critical-path outcomes. Do not waive budgets or tests.

Actual prior formal #69 and production #70 summary manifests both validate unchanged through the default path: 273/273, 7,688 assertions, 100 trace validations. Formal #69 aggregate bytes identical to the already emitted artifact summary SHA-256 f0c03d2d803ccb1d0f07cc81a3ef6d7935fa9df412a8193f6104f2fe8cb1e515. Pure gate/unit logic tests 11/11 normal and 11/11 Python -O; mocked optional runner orchestration and synthetic negative manifests are not gameplay evidence. No new actual game suite, renderer, workflow or deployment has been run for this plan.
