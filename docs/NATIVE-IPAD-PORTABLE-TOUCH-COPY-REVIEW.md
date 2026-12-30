# Native iPad portable touch wording — held source, no device claim

Exact parent a5db733fe6ba1b7d209b5b02e89e82e7e60f40bc, tree ea8b580f8a2571bfdd9e32293d2dd113bf98029e. Eligibility/source comparison plan is independent docs-only 64492260364a55cb3899ce82b5fbcb3752ad69ed. This first candidate does not include Swiss new dock, compact Garage, native safe-area owner changes, settings fallback or any overlapping native UI source. Current Web 5e0d514239a48ffb754d41165f42832e9685fe7e (reported actual short/wide Garage fixture green) and earlier fc6a/79ce carry identical nine selected portable blobs. Source-only here: no actual Godot parser, fixture, macOS compile, IPA or host activation by this change.

- Exact helper touch_copy_review.gd 43d1065301333bd6d027571ac190528ffad7a22b.
- Registry rebased to native dac9d1bc5e744363b9c1de271f8d313300243552: five original native-line hunks 45,73,151,170,174 only. Same default-OFF optional CLI flags, negative wins, effective dependency on direct touch, status reason, saved choice retained. Existing guarded HUD Web JS line is byte-identical; no new query/JavaScriptBridge/DOM code and no Web-specific conversion helpers.
- Exact portable wording only (validated line diffs against a5db): free_explore_panel8183e414, advanced_trials62569c95, tire_trials10bb26f3, avalanche3b39a4a8, chaos_creator81c1072c, tire_lab2fa2aeb9, golf_timing_hud5edd510d, everest_launch_panel4c37af3e. Same original UI callbacks, game state/physics/score/renderer, optional labels/read-only availability hints and touch-only direct launch contrast. All nine blobs byte-readback equal current 5e0d.
- Existing native Descent/Garage/Swiss/Everest stage/Hub/Nav/Settings/bridge ownership, actual touch profile/map/provenance, ordinary input, original export and project bytes stay unchanged. No compact Garage or Swiss panel adopted yet; no user-ready full native touch claim.
- Stage guard updates 23 exact runtime pins and retains eight original non-Web/native unchanged pins; explicitly rejects absent-only Web cancel/portrait/legacy additions. Build script requires new compiled helper and exact portable mode path witnesses in real export logs, retains existing physical asset/plugin checks. No quality, preset or project changes.

## Targeted actual QA (not executed here)

New tests/native_touch_copy_review_qa.gd 8158de1b16c488d9d3731b2f3af25c693b93dbbd uses actual PlayerSettings autoload and actual startup-latched registry; no fixture storage mutation. Use separate fresh named disposable XDG_DATA_HOME containing native-copy-qa, XDG_CONFIG_HOME/XDG_CACHE_HOME and TOUCH_JOURNEY_ISOLATED=1. Each process runs actual Godot 4.8 headless:

godot --headless --path <exact>/godot --script res://tests/native_touch_copy_review_qa.gd -- --native-copy-qa-arm=<arm> <flags>

- stock: no additional flags, expected 15 checks / 0 failures.
- positive: --touch-first-controls --touch-copy-review, 15/0.
- touch-only: --touch-first-controls, 15/0.
- copy-negative: --touch-first-controls --touch-copy-review --no-touch-copy-review, 15/0.
- touch-negative: --touch-first-controls --no-touch-first-controls --touch-copy-review, 15/0.
- saved-off: actual pre-seeded disposable user://tirechaos-settings.cfg explicit false for touch_first_controls, --touch-copy-review only, 17/0. Old markerless explicit false is valid; preferred explicit provenance marker. No fake platform or write to user's save.

Require actual parser and strict no SCRIPT ERROR/Parse Error/ERROR/FAIL + rc0, actual startup mode status and before/after hash. Scope only pure wording/registry and preference dependency; no actual scene route or physical touch claim. Re-run existing actual native mode journeys and screenshot/real device QA separately. Source static validation done read-only on Linux: Python AST and 23/8 pin count, Bash syntax; no actual engine claim.

Next narrow candidates (not composed): native non-explore actual Swiss dock source + separate declared full-rect safe-area owner (Hub/Settings/running/handoff and exact scene identity); qualified final 5e0d compact Garage merged with existing native close_panel/owner, prospective actual safe-size fit before owner commits, no duplicate inset/capture. Separate native saved-OFF geometry presentation via native point measurements only. Retain all positives and explicit negatives, true full native Metal Forward+.
