# Held Web circle raster review — exact export and served-byte provenance

This is narrow source-only QA, not a game or renderer change. Exact parent
`8efa9551770480e5badba3ad7d1d1dc6b8096e22` is the metadata-only child of the
parallel raster review source. The earlier real source physics witnesses, raw
artifact thresholds, launch controls, image readback, route timeout (2,700
seconds), 90-second no-progress guard, 120 exact ordered pairs, terminal and
auto-READY checks, negative default geometry/raster equality and positive real
raster exercise remain unchanged. No promotion or automatic appearance claim.

## Full immutable export and actual HTTP evidence

The single shared production-shaped world-preview Web export is still the
only PCK, JS, WASM and base HTML used across all three independent arms. The
new `tools/web_export_provenance.py` verifier requires a unique-key
`build-manifest.json` listing the exact complete set of ordinary exported
files, including zero-length `.nojekyll`, every auxiliary JavaScript/worklet,
image and license present. It independently streams all file bytes, checks
sizes and SHA-256, rejects missing, extra, duplicate, malformed and symlinked
source-files, and separately binds the manifest itself. Artifact uploads must
include hidden files; otherwise this gate correctly fails.

Each temporary QA arm still symlinks the exact export except for the launcher
HTML. Its only possible transformation is the exact existing constant
`previewArgs` block with the known positive/negative flags. The stock wrapper
remains byte-exact. The expected launcher is derived deterministically from the
original file, not from observed browser pixels or a self-reported shell.

Before starting actual gameplay, the test independently streams every file
from the actual local arm HTTP origin, including the build manifest, and
requires exact response status/URL/Content-Length/bytes. Only that arm's
transformed HTML is expected to differ from the original build manifest.
The real Playwright navigation captures the HTTP response status, exact
requested URL, request method, byte length and SHA-256 of
`response.body()`, then independently compares it to the expected transformed
launcher. The actual Playwright `browser.version` is recorded alongside
the real WebGL renderer/vendor, user-agent and viewport. The raw status and
arm manifest must agree. Independent aggregate recomputes expected transforms
and full exported bytes from the downloaded original export, validates all
raw statuses and rejects different browser versions across the arms.

This is HTTP data provenance, not a performance test. Local verification of
all files occurs before gameplay timers and is not included in the independent
actual 2,700-second route cap. The aggregate still compares no cross-machine
timing metrics.

## Validation scope

Local source-only QA: 24 tests pass (existing 17 synthetic validator tests
and seven additional small export / real localhost HTTP transport tests).
The fixture has synthetic file contents, not a Godot game. It exercises
hidden and auxiliary files, duplicates, extra and missing files, exact
wrapper flags, actual streamed HTTP body and mismatch rejection. A direct
synthetic Playwright navigation smoke was attempted but the fresh cloud
`/usr/bin/chromium` launcher has no `/usr/lib/chromium/chromium` executable;
this does not verify actual browser rendering. No hosted job, export,
production workflow change or real raster claim in this commit.

A separately reviewed workflow-only child is required for actual raster
execution. Unique push-filtered held branch, attempt one, exact source pins,
strict unchanged tracked source before/after import and export, all inherited
untracked import metadata recorded without reset/allowlist, always upload
available raw evidence. The three independent hosted arms each consume the
same verified artifact, and the final strict aggregate validates actual
route and pixels or remains red. No automatic retries or promotion.
