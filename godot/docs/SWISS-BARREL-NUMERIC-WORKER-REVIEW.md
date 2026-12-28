# Swiss physical barrel numeric worker review — HELD, test only

Stacked on held queue policy
`4dba42fd8b14b270f5ba74d5e06b11b7b578015b`.
No production scripts, gameplay flag, shape installation or live engine
adapter added. The visual-only source dent branch is unchanged. This
demonstrates actual worker computation and cancellation, not a released
physical barrel.

## Worker boundary
The existing exact convex slab support algorithm is refactored into
`tests/swiss_barrel_numeric_proxy.gd`: no mutable static cache, Node, Mesh,
Shape3D, PhysicsServer access or engine shape construction. Main-thread
test source wrapper alone reads exact imported source positions and hull
topology. It extracts numeric arrays of original centered source triangle
positions, exact hull vertices and outward face indices. The worker
receives a serialized value-only source packet, computes and retains
private numeric base slabs and exact source vertex/edge interpolation
witnesses. Deformed positions/patches and job identity arrive as separate
serialized numeric snapshots. No shared mutable source cache or live
resource references cross worker boundary.

One actual persistent Godot Thread with Mutex/Semaphore mailbox, one
in-flight job, encoded input/output. Object payloads rejected recursively
before encoding and after decoding; depth, counts and packet size bounded.
Immutable per-job numeric data copied by serialization, exact stage epoch,
target, instance, revision, prior physical revision and snapshot token
round-tripped. Worker output includes only geometry numeric values and
identity. Measured worker time includes decode, numeric build and encode.
Actual engine resources are never created or changed by worker. Main-only
test adapter uses existing held bounded queue policy and owns only numeric
input/output tokens. It deliberately never takes a live install permit.
Malformed identity/geometry or invalid cache produces numeric failure,
not an abandoned busy thread. Stage cancellation discards old result
after real worker completion; clean shutdown joins actual worker before
releasing immutable inputs. No future stage inherits stale output.

Godot references:
[Thread-safe APIs](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html),
[Thread](https://docs.godotengine.org/en/stable/classes/class_thread.html),
[Mutex](https://docs.godotengine.org/en/stable/classes/class_mutex.html),
[Semaphore](https://docs.godotengine.org/en/stable/classes/class_semaphore.html).

## Actual proof
```sh
godot --headless --path . --script res://tests/swiss_barrel_numeric_worker_qa.gd -- --swiss-authentic-barrel-review --swiss-authentic-barrel-dents-review
```
25/25, clean. Uses actual production authenticated source barrel and
two genuine mini-car Jolt impacts, current visual-only dent geometry,
actual Swiss unique score ledger. Initial physical source hull unchanged,
first45.793533Ns and second49.845715Ns, one440pt hit. Entire physical JSON
record exactly equals prior visual-dent actual fixture including both
positions/velocities, body basis/spin/mass and counts. Sorted JSON SHA256:
`a6f679bc31e0aec89f000627eccf2a42cec8ed94bc9752e928ac4969538354b0`.

Exact worker generated cache == main numeric cache, exact actual first
and second deformed source results == synchronous geometry, serialized
Godot value bytes SHA256:
- Cache `f0f089ef0efb0dd374d40f547de5571a4df29e11d40036325878152274b4709d`.
- First source geometry `33c0e0db6e39a69cb1c68f1c7717772ef042e5a60c07d014a9f146d29ee086a2`.
- Actual second source geometry `228f4fa89f47e0ba592325c6c835690833cb6ad52297c6b10d6355c6f6c1e01d`.

Source packet58,672 bytes, numeric cache143,120 bytes. Final actual cold
prewarm16.634ms; first actual worker job3.066ms (stale canceled result
discarded), newest second4.876ms (accepted). Prewarm is separate from
live work and should occur before gameplay if enabled in future.
32 simultaneous actual numeric requests: admits8, immediately visual-only
fallback24. All8 accepted queue inputs computed exact geometry by real
worker, ready cap4 accepts4, drops4; peak ownership8 snapshots/4 results.
Warm burst worker decode/build/encode measured3.725–7.247ms on local cloud
CPU, all <15ms worker budget for this run. No claim of live32 body physics,
native/Web frame pacing, or actual per-frame main shape budget.

Actual stage switch while worker busy retains immutable input, discards
old result upon completion and processes current stage output. Actual
malformed value-only identity packet returns empty failure geometry and
worker reusable. Actual invalid numeric prewarm returns empty failure
cache, rejects subsequent requests and joins cleanly. Actual shutdown
while job active joins real thread and leaves no pending worker, snapshot
or result ownership. Actual Mesh and Node serialization rejected.

## Existing feasibility regression
After numeric refactor, prior compact physical-source feasibility and
no-replacement control commands re-run29/29 and26/26, no errors/warnings.
All previous exact first, direct support, Jolt rays, visual ray, second
impact, second support and floor JSON physical records identical in
both arms. Resource geometry, swap inertia/conservation and second
revision records also identical after excluding measured wall-clock timing.
No production source changes. The worker test itself does not install
shapes, and the previous test-only physical feasibility remains held.

## What remains
This is a real numeric worker, not a live runtime shape adapter. Next
candidate must keep exact first contact and current visual dent behavior,
prewarm before play, measure actual main snapshot/ownership cost, observe
all actual contacts and current residency/instance/revisions, enforce
queue preflight/main permit/budget and actual immediate + following solver
readback, and hold/fallback on any failure. No worker-created engine
resource or shape mutation. Do not enable until actual live streamed
native/Web route, profiling, rollback and repeated support stability
qualify; no full softbody/FEM claim.
