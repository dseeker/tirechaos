# Swiss physical barrel bounded work policy — HELD, source design only

Stacked on test-only physical proxy feasibility
`9b196198c1fe1dae96d1e4e50279b06726c20f23`.
No game runtime import, worker thread, main shape transaction, feature flag
or release default is added. Pure data scheduling contract in tests only.
The visual-only authentic barrel dent candidate is independent and
unchanged. This is not an implemented physical gameplay feature.

## Why this budget
Actual compact Jolt feasibility established physical source concavity,
same first contact, repeated solver response, conservative measured local
tensor/angular momentum/energy approximation below strict0.02%, and ground
support. But actual 8/32 serialized source geometry replays took35–41ms /
134–154ms and actual one main eight-shape install~2.1ms. Godot physics at
120Hz has8.33ms per tick. No synchronous bulk building. One separate worker
and throttled deferred main install are the next experimental boundary,
not product acceptance.

## Numeric worker and ownership boundary

1. On main thread after a genuine normal-contact visual dent revision,
   preserve stable source target ID, stage epoch, unique body instance
   generation token, current visual revision and current physical shape
   revision. If the physical candidate is disabled or unsafe, retain
   conservative original/last verified collision and current visual dent.
2. Prewarm the immutable source slab and exact edge-witness cache before
   live work, then copy numeric arrays only: exact original hull points/
   outward faces, source-space triangle witness indices/fractions,
   deformed indexed positions with y unchanged, patch parameters, scale
   and source signature. The current feasibility builder still calls
   source Mesh.get_faces() while preparing cache; **refactor that preparation
   to main-owned immutable numeric data before worker use**. Do not send
   Mesh, Node, Shape3D, PhysicsServer, visual instance, body RID, callbacks,
   or live scene state to worker.
3. One worker consumes immutable snapshot token. Return only numeric
   convex band points, support/envelope validation data and revision token.
   No engine resource creation, mutation, scene access, or shape install
   from worker. Use an actual platform-safe worker implementation only
   after this policy is adopted and tested; no thread launched by this
   candidate.
4. Queue keeps at most8 pending revisions,4 ready results,1 in-flight
   worker,1 main transaction or next-solver verification. Coalesce only
   newer visual revisions of the same epoch/target/instance; older pending
   or ready output discarded, canceled running input retained until real
   completion. Unrelated targets FIFO. Full queue/ready cap, invalid
   geometry, stale epoch/revision, 15ms measured worker budget overrun or
   expiry after120 physics ticks (1s at120Hz) means visual-only fallback.
   Overrun pauses new worker/installs120 ticks.
5. External main adapter owns all immutable numeric payloads and private
   old-shape rollback handles. Policy only retains bounded opaque tokens
   and exposes `owned_tokens()`; adapter prunes every non-live token after
   each operation, retains canceled in-flight input until actual worker
   completion. Do not accumulate result or release history. Tokens unique
   in each domain, stage invalidation holds old worker slot until return.

Godot thread-safety guidance:
[Thread-safe APIs](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html),
[WorkerThreadPool](https://docs.godotengine.org/en/stable/classes/class_workerthreadpool.html).
Actual engine frame clock monotonic, stage epoch is separate. Adapter must
call policy from main on actual physics frame indices.

## Deferred main install contract

- Candidate results do not authorize any physical change. Main requires
  exact current epoch/target/instance, same source and immutable result
  token, visual+prior physical revisions, actual resident finite body,
  unfrozen and not sleeping, actual all-manifold contact observation
  (tire, debris, terrain), contact-free for at least3 consecutive physics
  ticks. Missing observation, stale revision, nonresident body or unsafe
  state never permits an install. A valid but still touching body may
  wait until expiry; no timer alone permits a mutation. Real all-contact
  monitoring at spawn and exact first-contact parity need implementation
  testing. If a body never separates from terrain, visual-only is
  intentionally retained.
- Geometry support/envelope result independently validated against current
  immutable source and current visible revision. Actual original auto
  inertia tensor captured before any physical shape revision. Current
  original-tensor diagonal approximation must pass strict relative tensor,
  angular momentum and energy error <0.0002 (0.02%) at current measured
  motion. No NaN or absent evidence, no calibrated steel law claim.
- Require measured remaining frame headroom >=3500µs; at most1 install
  every4 physics ticks, measured install budget2500µs. These are
  conservative provisional budgets, not proven frame pacing. Postinstall
  overrun pauses all new work120 ticks; do not make a second expensive
  rollback merely to hide timing after a valid physics transaction.
- Main only creates collision shape resources and retains old shapes and
  original inertia handle. Revalidate exact same physics frame and live
  observations immediately before deferred shape swap outside solver.
  No force/torque/pose/linear/angular velocity correction. Preserve body
  mass/COM and score/retirement. Recheck actual immediate tensor/momentum/
  energy/pose/velocity/mass/COM/support before next physics step.
- Immediate failure: restore old shapes/inertia synchronously before next
  solve, confirm rollback, hold stage visual-only. If rollback cannot be
  confirmed in same frame, fatal hold; no automatic stage reset. Keep
  previous-shape rollback handle on main until verification or confirmed
  safe disposal. Worker has no access to this handle.
- Even an immediate pass is only `installed_unverified`. Exact next
  solver frame actual finite body and original-tensor conservation/
  support checks required. No further install while verification pending.
  Following failure or missing exact frame is fatal held status; arrange
  safe restore/disposal on main, do not claim a later rollback retroactively
  undoes a solver step. This makes failure visible rather than masking drift.

## Pure policy QA — no actual threads or runtime shapes
```sh
godot --headless --path . --script res://tests/swiss_barrel_physical_queue_policy_qa.gd
```
41/41 deterministic assertions, no errors/warnings. Fixture models
validated numeric evidence only; it is not an engine timing/worker proof.
32 simultaneous requests admit8, immediately visual-only24; one worker,
ready cap4, TTL, superseded/stale worker results, duplicate token
rejection, prior stage cancellation, bounded ownership tested. Missing
observations, insufficient frame headroom, recent contact, stale revision,
nonresident/frozen/sleeping body, false source geometry, nonfinite or
threshold-equal conservation reject. Main revalidation, max1/4 tick
install, 2.5ms/15ms backoff, exact following-frame verification, safe rollback
stage hold, unverified/late/following-failure fatal hold explicitly tested.

## Explicit held status and required next gate
Need real immutable numeric cache extraction, actual single worker, bounded
adapter, data ownership cleanup including stage unload, actual contact-free
detection under streamed terrain, and measured main deferred install
transaction. Reproduce exact first contact vs visual-only/default/explicit
negative; verify repeated actual physical impacts, natural support/rest
and replay shape history, stale/disposed body cancellation and actual
rollback. Profile 8/32 live barrels on native hardware and Web, keep
original visual-only fallback when safety or frame budget fails. No
full soft-body claim, no activation, no production changes in this branch.
