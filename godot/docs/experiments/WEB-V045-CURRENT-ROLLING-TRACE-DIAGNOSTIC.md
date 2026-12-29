# Separate exact current baseline/default-off detailed rolling trace

Current composition `612daaf40c5c8f8d6bd3bc84987c8774beb1795e` and prior
local RED evidence `50a0711b7d1895918e32ae80284c8291b7e1ad06`.
The original current stock rolling QA 3/4 RED remains preserved; positive
and explicit negative matched the old witness, not the current stock.
This separate diagnostic must not turn that failure green or infer a
public a038 regression without actual baseline evidence.

One exact external QA fixture, run **once each** against the public exact
a038 project and exact optional current default-off project. Keep the
actual same existing public Space handler, same `--capture-mode`,
`--web-stable-shadows`, fixed-fps120 headless, fresh isolated profile,
same original 10+30 READY physics steps, same existing projector and
1,020 actual rolling ticks. No positive or explicit-negative review
switches in either selected arm. Public baseline uses existing projector
without optional property; current default-off requires actual property
false. No runtime source, body, camera, time scale, scoring, target or
preference changes. The original fixture's >20m strict displacement,
physical events, visibility/query budget and 1,020 ticks remain required.
The only additional work is read-only per-row collection and a single
post-run JSON write (no per-tick disk I/O).

The fixture retains exact original physical and shadow SHA row format,
and detailed actual target initial state, settings, stage/tire/spec,
pre/post Space state, 1,020 per-tick tire/velocity/angular/transform,
camera transforms/FOV, global solver/process and scene/world clock,
score/hits/time_scale/route, contact names and actual transforms, and
shadow boundaries. The independent Python comparator reports first
divergent body/camera/simulation/route/shadow/legacy row, exact initial
target registry/launch and source/fixture identities. A source
difference, old gate failure or row mismatch remains RED. Even if both
new diagnostic runs match, it does not erase the earlier stock-only
failure; observation overhead and legal simulation initialization may
affect reproducibility. This is diagnostic, not visual acceptance.

The fixture resides outside Godot source. Verify each independent
project's actual tracked source blobs/modes against exact base subtree,
no hidden runtime edits, preserve any generated metadata separately.
Reuse existing isolated imported cache only if actual exact project
parser succeeds; if public source import produces its known
contact-chips UID sidecar drift, record that metadata and stop rather
than quietly reset or claim byte-exactness. No source or profile reuse
between actual route arms except a verified read-only asset/import
cache copied into each independent project. Ask coordinator for one
exclusive bounded slot; no blind retries.

Example (once per approved exact project, isolated XDG data/config/cache/runtime):

```sh
timeout 90 godot --headless --path <exact-project> --fixed-fps 120 \
  --script <external-fixture>/web-v045-current-rolling-trace.gd -- \
  --capture-mode --web-stable-shadows \
  --review-source-sha=<exact-public-a038-or-current-612da> \
  --row-output=<new-independent-output>
python compare-web-v045-current-rolling-trace.py \
  --fixture <exact-fixture> --baseline <actual-a038-json> \
  --current <actual-612da-json> --out <comparison-json>
```

Source-only until actual parser/run approval. No actual baseline trace,
new current trace, browser renderer or production changes here.
