# Dedicated iPad Web responsive owner (held review)

Source-only successor of exact 9bdbcf7be24df3d87565569c335c3e73363b0ec9. Retains the exact previously reviewed portrait owner identity, PlayerSettings startup gate, touch binder cancellation method, QA WebStatus field and original portrait and landscape pure policy files. No changes to the native project, browser shell, export settings, assets, quality settings, physics, launch, scoring, camera properties or persistence.

The existing dedicated full-quality Web and actual touch-first session gates must both be true. Portrait and landscape are independent explicit opt-ins, both default OFF:
- Portrait: `--ipad-portrait-expand-review` / `?ipad-portrait=1`; corresponding CLI negative, `ipad-portrait=0` or `no-ipad-portrait=1` wins for that orientation.
- Landscape: `--ipad-landscape-expand-review` / `?ipad-landscape=1`; corresponding CLI negative, `ipad-landscape=0` or `no-ipad-landscape=1` wins for that orientation.
- Both query flags can be combined. Existing saved touch OFF is never overridden. An ordinary or native session has no owner. True 16:9, one backing-pixel rounding, wider landscape and any non-selected orientation retain the original 1600x900 KEEP settings. No forced rotate or resizing.
- Three states: legacy (1600x900 KEEP), portrait_expand (960x1280 EXPAND), landscape_expand (1600x900 EXPAND). Valid actual CSS x DPR backing must exactly equal the actual Window backing, with no automatic downscale, before transition. The existing stable 100ms sample and text-focus guard remain. The only startup exception is before any scene or navigation owner exists. Every live change, including restoration, calls the existing real touch owner cancellation boundary before the two synchronous content-scale setters and revalidates the actual sample and original owned contract. Any failure blocks the switch; no input synthesis, no camera property edits and no root-window or canvas writes. Same-state resizes do not add an owner write; ordinary resize handling remains.
- Historical diagnostic field `ipad_portrait_review` and internal owner names are deliberately retained for compatibility; read-only snapshot adds layout, portrait_enabled and landscape_enabled. Historical portrait boolean still means portrait_expand only. No new QA setters.

## Independently inspected actual isolated engine receipt

Official unique workflow 7011b85b00a2e069d43dd32a943e08217ffeb1e6, [run 52636641877](https://github.com/dseeker/tirechaos/actions/runs/52636641877), job162887922796, attempt1, green. Actual official pinned Godot 4.8 binary 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a. Raw logs show both parsers plus 26/26 pure policy and 89/89 isolated real engine geometry checks, eight actual snapshots and two camera field measurements, source guards green. Official artifact 18193716346, 12757 bytes, sha256 0fcf677c5f051f7e4acfd4c62ec8bfe4032ce24878fb49cec1d4625e7ea4d171, expires 2027-01-05T23:26:38Z. Connector materialized ZIP; independent archive rehash unavailable because cloud is offline.

| Actual backing | Original mapped region | Expanded logical | Expanded mapped region | Camera horizontal half field (old -> new) |
| --- | --- | --- | --- | --- |
| 2360x1640 | 2360x1327, y=157 | 1600x1111 (actual integer engine result, not estimated 1112) | 2360x1640, origin 0 | 53.756191 -> 47.857206 degrees |
| 2048x1536 | 2048x1152, y=192 | 1600x1200 | 2048x1536, origin 0 | 53.756191 -> 45.654258 degrees |
| 1920x1080 | 1920x1080, origin 0 | 1600x900 | unchanged, legacy | unchanged |

Actual headless test retained quality scale property 1.0, anchored full-rect Control, camera transform, 75 degree vertical FOV, center ray and exact restoration of the original engine fields. Reported dummy render texture sizes 3481x2421 and 2622x1967 are not WebGL drawing buffer or GPU measurements. Camera projection changes naturally with aspect; no promise that old camera composition remains aesthetically ideal.

## Required next gate, not performed here

Full actual owner import/parser on exact held composition. Separate genuinely served dedicated Web build, exact source and payload hashes, verify actual Linux Chromium (not physical iPad Safari) explicit positive/both, independent negative, default, saved OFF and ordinary routes. Actual three-state rotation and exact 16:9 restoration, same backing/DPR/quality, real visible clipped touch targets at least 44 CSS px, actual canvas transforms and read-only already-created GL drawable/raster evidence and screenshots of actual scene upper/lower bands. Hold real charge/map/slider/world touch across transitions and verify real owner cancellation, no extra launch/score/save, subsequent legitimate touch succeeds. Same source gameplay/physical invariants; no claim of actual game visual or hardware acceptance from isolated headless engine proof. Physical Safari and native remain independent gates. No activation/public export in this candidate.
