# Experimental world preview: browser export, not production release

The desktop launch option `--v04-world-preview` is supported in a *separate
explicit browser build*:

```sh
python3 godot/tools/build_web.py --world-preview \
  --stage-dir /tmp/tc-v04-preview-stage --output /tmp/tc-v04-preview-dist
python3 godot/tools/test_web.py --world-preview \
  --dist /tmp/tc-v04-preview-dist --out /tmp/tc-v04-preview-evidence
```

A plain `build_web.py` command still produces the normal false-marker
stable export. The browser shell has a single fixed Boolean substituted
only in the disposable staged copy. The preview uses the official [Godot
4.8 Engine JavaScript args configuration](https://docs.godotengine.org/en/4.8/tutorials/platform/web/html5_shell_classref.html)
to pass `["--", "--v04-world-preview"]` after the engine's actual
`--main-pack` arguments. The ordinary compiled Godot scene sees the exact
same user argument as desktop. No URL query can supply arbitrary arguments
or bypass career progression. The separate `?qa=1` query remains existing
read-only runtime observation only.

The artifact-only **Experimental v0.4 world preview browser QA** workflow
is manual dispatch, contents-read permission only, no Pages or release
deployment. It uses the official checksum-pinned Godot installer and
uploads its preview files only after successful preview launch/navigation
smoke. The current standard deploy workflow and full terminal gate remain
unchanged; do not substitute the short preview test for that gate.

## Renderer and test scope

The same export retains single-threaded WebGL Compatibility, Jolt120Hz,
no physical light units and no GDExtensions. Optional native Terrain3D,
analytic compute clouds and GPU-only effects are not enabled by preview.
WebGL build assets are resized using existing staging policy, not native
asset changes. The kilometre-scale Irish profile test verifies real initial
world variant, full physical bounds, exact shader, camera distance,
actual garage eligibility, mouse stage loading, actual keyboard launch,
solver movement, hit/score/audio counters and explicit player reset. It
does **not** declare a regional natural terminal clear or verify all
geographic stages in the browser.

A real initial WASM trial caught a latent GDScript compiler issue from a
desktop-only atmospheric feature: the WebGL export lacks the RenderingDevice
method entirely, so a statically compiled call failed even in a dead branch.
The native feature still checks the exact same actual RenderingServer
method/value via an explicit capability check and dynamic call. No physics
or scoring was changed, and the strict browser error check remains intact.
Native Godot headless actual API probes in Compatibility and Forward+
returned the same null device through both direct and dynamic method access,
as expected with no graphics display. That does not claim hardware GPU
verification.

## Actual local export and preview browser result

Verified official 4.8-stable template archive SHA-256
`b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78`
using the existing installer. The original system Chromium wrapper lacked
its executable and the Playwright CDN denied the headless-shell download.
Instead the author verified the official Debian trixie `InRelease` against
the installed archive keyring (three valid signatures), verified Packages.xz
against the signed metadata, then locally extracted official
Chromium 156.0.8078.79 headless-shell and common packages after validating
the package SHA-256 digests:

- shell: `3effad373d85df1bb998bb88a5768aa3b8cf715a2e0e7a4723d384240169aa80`
- common: `29d9a33123bcc5aba47746eb89a72d973bf7a737e3820425c7496904f7235fbd`

No system install, display server, publication or credentials were needed;
this was a local CPU SwiftShader browser and not actual GPU performance QA.

Both actual builds succeeded: 117.9 MiB PCK (under the existing 160 MiB
budget), 148.8 MiB total. Their actual PCK hashes were identically
`dd76bceccee185e0f56877dfac5aeb0c30fdf8d2b0f9a1497d73414fe7134121`
and WASM hashes identically
`ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0`.
The actual HTML files differed only in the fixed Boolean preview marker.

The strict browser preview smoke **passed, exit 0**. Actual WASM logs identify
WebGL 2.0 Compatibility and single-threaded Emscripten 6.0.12 without
GDExtension support. The scene was visibly ready with 105 authored targets,
real Irish regional bounds [-160,1280,-480,480], actual regional PBR web
shader and 4154.317m camera far plane. The real F8 mode hub opened and
closed, G showed the real career garage with solely the first stage
available, and clicking its actual canvas "Load Mountain" button rebuilt
the Irish world (distinct Godot instance IDs). Actual Space release
traveled 40.9237m in 4.7183 game seconds, hit one actual carton and
registered score314 and two audio events. Actual R reset rebuilt the stage,
restored five shots and reset score/hits, without awarding any clear.

Seven original browser screenshots and raw status/runtime logs were
preserved. No JavaScript/GDScript/shader errors, only one ReadPixels
performance warning. Software rendering observed 1–4 fps (not accepted
as hardware frame-rate or final graphics quality). No browser claim is
made for higher regional stage full terminal playthroughs.

## Stable counterpart full terminal gate

The actual separately built *false-marker* export also passed the
unchanged complete browser terminal test, exit 0. Godot reported
`world_preview_active=false`, no effective preview flags, actual legacy
Irish turf shader, bounds [-58,302,-120,120] and 650m camera far plane.
Keyboard launch made the expected first 315-point impact. Natural
unsteered run reached a genuine **RUN COMPLETE** terminal event at
21.839746m radial distance / 23.085756m path distance / 10.664839 game
seconds, with three unique hits, 612 score, 43 correct distance bonus.
Final motion was supported and sleeping, zero linear/rim speed,
2.008333s rest and 0.000097m drift, within the physical map. The actual
three-second automatic countdown returned to READY with four shots and
the real 612 score/three hits intact; the stage was not cleared.
The original terminal-policy assertions, including score bonus,
actual physical bounds/policy and zero-speed rest, all passed. Seven
actual stable screenshots plus raw runtime/status logs were preserved.
No JavaScript/GDScript/shader errors, only ReadPixels performance warning.
No hardware performance or live publication claims.
