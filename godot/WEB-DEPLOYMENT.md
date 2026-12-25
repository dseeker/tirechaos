# Browser release / desktop releases

The production game is built from `godot/` only, not the original JavaScript prototype. The GPU-intensive desktop edition remains Forward+, with its original full-resolution imports and physical lighting. The browser edition is WebGL 2 Compatibility, single-threaded WASM: it does not depend on cross-origin isolation headers (ordinary GitHub Pages cannot guarantee them).

## Build and verification

A CI run on `godot/tire-lab` builds and verifies the staging version **without changing the public site**. A run on `main` must pass the same native and browser tests before the Pages job publishes the artifact. Standard GitHub-hosted Linux x64 runners are free for this public repository and independent of the owner’s local runner. The previous Pages site remains until a successful deployment completes. A branch other than `main` never deploys, including manual workflow dispatches. Native Windows/Linux archives are separate artifacts after the same quality gate; no binary is committed to source control.

Install the Godot editor and templates locally (Linux x64) with `bash godot/tools/install_godot_ci.sh`, put `$HOME/.local/bin` on `PATH`, and run:

```bash
godot --headless --path godot --editor --import --quit
python3 godot/tests/run_campaign_qa.py --out /tmp/qa --jobs 3
python3 godot/tools/build_web.py --output /tmp/tc-page
python3 -m pip install playwright==1.62.0
python3 -m playwright install chromium
python3 godot/tools/test_web.py --dist /tmp/tc-page --out /tmp/tc-browser-qa
```

The actual release export is hosted at `/tirechaos/` by the automated smoke test, matching the GitHub Pages project subpath. The test clicks PLAY, waits for the real campaign scene, validates WebGL renderer / Jolt / target count / shader, uses keyboard input to launch a real tire, verifies distance, positive score and foley events, checks a genuine run result and mode hub navigation, and captures rendered browser frames and runtime logs. The QA status is read-only and available only at `?qa=1`; normal sessions do not expose that hook. It does not force any gameplay outcomes. Chromium smoke hard-fails on script, shader or page errors. Test logs and screenshot artifacts show the actual result.

The verified Godot 4.8 release export from the base web integration build was 73.4 MiB PCK (104.2 MiB total). Its source import/export passed locally. Browser execution was not yet verified in the restricted build shell: Chromium requires a Unix socket prohibited there, and the separate cloud UI browser cannot connect to the shell's localhost. A real Chromium test on the CI runner is consequently mandatory before production deployment. This is not a GPU performance benchmark or full mobile browser certification.

## Quality levels and controls

Web uses the same scene rules, Jolt physics, 120 Hz physics ticks, tire catalogue, progression, replay, modes and local saves as the desktop. It stages texture imports at max 1024 px and uses simpler PBR terrain/water shaders, simpler calibrated lighting, coarser distant visual meshes and sparser decorative grass, and disables expensive/unavailable Forward+ effects. The route and physical terrain, target placement, physical collision mesh and scores are unaltered. Desktop gets the complete higher-quality scene on supported Vulkan hardware.

The web shell asks for an explicit PLAY gesture (audio permissions), provides progress and feature checks, and retains controls for mouse/keyboard plus basic touch UI. Desktop is recommended for the most complete experience; mobile touch, GPU/driver performance, audio-device compatibility and later-stage browser rendering still need device playtests. Load the Godot edition on a current WebGL 2 browser. If a browser does not support WebGL 2, the loader explains why it cannot start. A local `file://` launch is not supported; use an HTTP server.

For native desktop exports, keep the executable and sibling `.pck` together. The Pages site is not the native download; the Windows and Linux builds are available as workflow artifacts after the browser and gameplay gate passes. Native Vulkan performance still depends on the player's GPU.

## Versioned desktop releases

Every `main`, `godot/tire-lab` and `godot/versioned-release` push builds native Windows/Linux packages as
Actions artifacts after native QA and actual WebGL smoke. Main updates Pages.
A version bump in `godot/VERSION` on main (initial `v0.1.0-preview`) reserves
an immutable version tag only after successful QA and desktop packaging and
publishes a permanent GitHub Release with both native archives and
`SHA256SUMS.txt`. An unchanged version yields regular CI artifacts without
replacing the existing release. An explicitly pushed version tag must point
to main history and triggers the same gated release workflow. Pre-release
versions with suffixes are identified accordingly. A retry never silently
replaces existing binaries; a partial release can be completed and checksums
are verified. Tag builds do not deploy Pages (main does). The release job
alone gets `contents: write`; no personal access token is required.

The versioned workflow runs on standard GitHub-hosted Ubuntu runners for this
public repository so an owner-managed runner shutdown does not interrupt the
release. `godot/versioned-release` is an additional staging branch and never
updates Pages or creates release tags.
