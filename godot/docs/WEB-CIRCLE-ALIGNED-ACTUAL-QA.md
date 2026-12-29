# Held actual browser circle raster — exact engine identity and aligned launch

Original official [run 52548785290](https://github.com/dseeker/tirechaos/actions/runs/52548785290)
remains RED. See the separate compact exact raw summary and postmortem on
`docs/web-circle-52548785290-red-evidence` (commit
`4f02298486df983fde9818e324c1200d66d9f003`). All 360 actual PNGs decoded,
but original strict engine string check failed, only 60 READY exact pose pairs
and zero moving pairs matched, and four stock/negative READY PNGs differed.
Natural terminal and auto-return were not observed in the failed arms.
Do not treat this successor as a successful rerun.

## Exact engine identity

Pinned Godot 4.8 actual native probe in isolated XDG directories reported:

```json
{"build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","hex":264192,"major":4,"minor":8,"patch":0,"status":"stable","string":"4.8-stable (official)","timestamp":0}
```

[Official exact Engine::get_version_info implementation](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/core/config/engine.cpp)
omits a zero patch suffix from the human string. The actual previous
browser raw console independently reports
`Godot Engine v4.8.stable.official.6b1d9928d`, WebGL2 Compatibility and
actual per-row `4.8-stable (official)`. The new strict validator requires
all exact actual structured Engine fields and the original honest string,
plus actual Compatibility render method. Browser QA separately requires
the exact engine console banner, actual WebGL2 Compatibility console
banner, actual JavaScript `WebGL2RenderingContext` and GL/GLSL version,
renderer/vendor/UA and explicit Playwright browser.version. Independent
aggregate rechecks these raw identities, not a guessed string prefix.
Old raw lacks structured fields and new alignment witness and still
cannot pass this gate.

## Explicit launch alignment only for the isolated image diagnostic

`--aligned-launch` is allowed only with an isolated circle image arm.
It requests the explicit `?qa=1&temporal-review=images&temporal-aligned-launch=1`
URL. Normal gameplay, unaligned ordinary QA and timing mode are unchanged.

The actual Playwright Space press/release comes through the actual Godot
input path during the ongoing 60 actual READY captures. The explicit QA
adapter temporarily owns only that real key pair. After the final 60th
READY draw, it sends those exact duplicated key events through
`Viewport.push_input`; Godot invokes the existing public scene input
handlers synchronously. An actual READY/frozen/shot/run-id/tick-zero witness
must immediately become RUNNING/unfrozen/one new run/one shot consumed with
finite nonzero velocity, while process/physics frames remain unchanged.
Missing key release, duplicate input, late request, invalid state,
asynchronous launch or any deviation is RED. There is no direct call to
scene launch, no body transform/velocity write, no camera write, no pause,
no Engine time/fixed-fps mutation, no artificial terminal or scoring.

The actual launch draw anchors global process/physics IDs. The observer
records six separate actual pre-roll readback hashes at solver ticks
8,16,24,32,40,48 to preserve software readback workload without substituting
those for any of the required 120 PNGs. Moving images must land on the
*predeclared* exact launch-local ticks 56,64,...528, every draw exactly eight
physics ticks, consecutive actual process IDs, unchanged 1x and genuine
distance >=4. No nearest-tick selection or tolerance. A missed tick,
nonconsecutive draw or camera/pose mismatch is RED, even if actual renderer
performance varies. Both raw launch events and actual pre-roll witnesses
are mandatory in aligned mode. Existing exact 120 ordered pose pair rule
(including actual camera), actual route terminal and autoREADY at genuine
three-second countdown, negative raw PNG equality and positive real
geometry/raster exercise remain unchanged. The capture still uses actual
runtime camera, which can legitimately differ across independent machines.

The new observer also records actual process delta, world life clock and
available ground/meadow wind and regional weather shader clock uniforms
without editing them. Those values are diagnostic only. The old actual
READY control had four tiny background pixel differences
(despite exact poses, same geometry, and engine frame IDs). This is
unresolved; don't retrospectively add tolerances or infer shadow flicker.
The separate `diagnose_web_circle_ready.py` reporter derives its
predeclared ROIs only from actual projected hero mesh geometry (union
plus 8px guard) and exact shared source GRASS probe points (2px radius
outside the entire guard), never from observed pixel differences. It
reports actual matched READY pair pixel differences and exact compared
world/material clocks, separately from all strict acceptance checks.
Probe occlusion and independent raster variation may remain; no causal
or quality claim and no fallback to this diagnostic. It cannot
substitute for negative full PNG equality or the strict official gate.

## Local validation, not browser gameplay

Python validator/local HTTP and separate ROI fixtures pass 30 tests including strict
structured identity/console checks and explicit alignment positive and
negative cases. Actual pinned Godot 4.8 isolated tiny parser check of the
unchanged QA observer source and actual Viewport input dispatch toy fixture
pass 11/11. The toy scene validates synchronous public keyboard delivery,
unchanged unaligned input, queued pair, duplicate press and missing release
failures. It is not the game, actual browser, full project parse, renderer or
physics benchmark. No full Godot import, actual WebGL2 export, hosted run,
main change or release accepted here. Future inert workflow must first
parse actual complete project, record exact tracked clean source, then
run the separately approved single export and strict independent arms.
