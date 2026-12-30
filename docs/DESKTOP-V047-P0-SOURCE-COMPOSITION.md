# Held desktop v0.4.7 P0 source composition — precision launch and clear trial controls

**Status: source-only integration, not a release or actual integrated test result.** Direct public v0.4.6 baseline 440c9b90f74aeed8bd1e540b7c3cb5632999c4ed (tree c29caf6c41eddaafee537fb3eb3ff2480bffb953), exact independent launch source 708779b1722361b183d21cf76e4df4b8e1beba06 and exact Ring/Trials source 36fa9d729babc73c3cf54f7189171503cbae5fbc. No iPad UX/profile, Foley, material, cinema camera, terrain, assets, renderer, physics, quality, workflow, version or release changes. The standard Web remains the same profile. This is a staged candidate for review only.

## Four independent optional features

- Career / Exploration interactive launch instrument: ordinary aim / power, actual radial compass where appropriate; original authoritative Range and Launch, placement and physical gameplay remain unchanged.
- Career compact original READY controls: reflow the actual stock sliders and button at narrow sizes. Original instrument takes precedence when both explicitly enabled.
- Trials live rail: existing real speed, peak, objective and camera telemetry lower-side while rolling, with original dock fallback.
- Ring Toss compact loft: original loft controls stay reachable in narrow READY windows; no change to physical toss, score, or launch preset.

All four exact existing definitions are independently startup-latched, default OFF, explicit negative wins. Original 15 published definitions and order preserved, plus the original two launch definitions then two Ring/Trials definitions, 19 total. Three existing strict registry count checks updated from 17 to 19 (native migration and both ordinary Web Settings validators). No global enable, no silent saved preference overwrite, no physics or entitlement changes.

## Immutable composition scope

The connector comparison for both sources against exact440c finds only four overlapping paths: registry, native registry test, and two Web registry validators. Descent/launch and AdvancedTrials/TireTrials/HUD are wholly disjoint. Every independent runtime/fixture/evidence file below is copied byte-for-byte, with shared registry definitions composed preserving original text, and count-only validators adjusted. Exact Git blobs independently queried from each immutable source:

- launch docs/CAREER-LAUNCH-COMBINED-REVIEW.md — d5becf5fc4cc44f409cd4c2c8741d10631250fef
- launch docs/CAREER-LAUNCH-CONTROLS-NATIVE-WEB-REVIEW-PLAN.md — 665c09d842a0d532e71d23f3e1830c8b34569324
- launch godot/scripts/career_launch_instrument.gd — 0a99ecf6934bd0a9ffb15513a3a7b4a5476df61e
- launch godot/scripts/career_stock_ready_layout.gd — e2dfbf76adf75eabcd2c71f855ead76b7d9ed5da
- launch godot/scripts/cinematic_hud_art.gd — 786c5cb4ee3be0ac2b9031b610d4ffb0f72e09f9
- launch godot/scripts/descent.gd — 4844584f099397b0ebc5677f97f5465671c32941
- launch godot/scripts/descent_hud_art.gd — e135281711a37d83f8cbd5b49608131ae4e769da
- launch godot/tests/career_exploration_radial_instrument_qa.gd — 74fde49155ae374e0adb05bf5f53fda632a573ac
- launch godot/tests/career_launch_combined_review_qa.gd — db015127ee13b23a45acb4353bfc1ec9ae82a88c
- launch godot/tests/career_launch_instrument_review_qa.gd — a5b4977b1843315bef27ba596b2b9d759676ad32
- launch godot/tests/career_stock_compact_review_qa.gd — c2cd19d6c455b5e8c5c077bc50b3481cb964736b
- launch godot/tests/career_stock_ready_bounds_review_qa.gd — f08b82d2fc90a98defc1ba89a48f9d6dc68115d3
- ring docs/DESKTOP-RING-TRIALS-HUD-COMPOSITION.md — 356f50eb20a135e0c24e9b41c25d6e717b3e842b
- ring docs/RING-COMPACT-LOFT-HUD-REVIEW.md — 59d6e9dc8ee5b2689dd201f9a0c34c92ea480978
- ring docs/TRIAL-LIVE-HUD-REVIEW.md — 11d48f8f1a876b107498681b7c8569715f21f660
- ring godot/scripts/advanced_trials.gd — 09ff9c48a65a4d2ae7768491c35f3ba2b3d3543d
- ring godot/scripts/golf_timing_hud.gd — 776c65972a9b85c05aee4ce8bd1dcefb5b284b3a
- ring godot/scripts/tire_trials.gd — 376433a177b31d67166c22bedef67b668326ec03
- ring godot/scripts/trial_run_hud.gd — 3fb0f1b61c39f29a08529561557ecd5d74b5ffcb
- ring godot/tests/ring_compact_loft_review_qa.gd — ed8c6c0382fc325b760b0302e669dd9eea098d25
- ring godot/tests/trial_run_hud_review_qa.gd — ce1b2422bfa8fa81dbb7f699bfc7200939da97fe
- ring godot/tools/run_trial_live_hud_review.py — 166b3a907ab0f2fc4413ec15966f0fca19c49c90

No other source modification; earlier independent QA/red evidence remains preserved by original links and source histories. No test threshold change.

## Independent qualification before integration/release

- Launch source original combined fixture previously had actual narrow 720/800 instrument READY rows RED (special bounding/overlap issues), wide960+ passed. Root must incorporate only independently reviewed actual narrow correction if necessary; this frozen union intentionally uses exact requested 708779b and does not claim narrow controls fixed by composition. Existing signed/radial and stock compact independent actual evidence remains source-specific. Actual launch setup, one real shot, resize/focus, native/ordinary Web, default/off/negative combinations, locked cases and career/Explore save/physical parity on the final composed source mandatory.
- Ring/Trials held source actual native logical qualification [52808850037](https://github.com/dseeker/tirechaos/actions/runs/52808850037) began source/import/parser green for narrow/normal; matrix all seven modes and six sizes and actual Ring 100-point terminal pending. No new combined route pass yet, original stock narrow failure remains if feature OFF. Actual native raster and ordinary Web feature settings/playability separate. Existing inherited failures must not be reclassified as green; default OFF stock is unchanged.
- Verify all four flags individually and independent ON/OFF mixes, actual saved OFF restart and CLI positive+negative with no config overwrite. Check all 19 Settings categories/registered features via original strict fixtures, unchanged profile/renderer, no latent duplicate controls or wrong scene. Existing controller/keyboard/pointer paths maintained. Cross-journey from Career and Explore to real Ring and Trials, title/return/retry, scores and saved progress verified without QA state injection. 
- Native matched screenshot review at representative narrow and desktop sizes and all seven modes, actual control geometry, readable subject/telemetry, true launch and running camera. Main game desktop Forward+ is visual reference, not headless or mobile raster. Browser ordinary published profile should pass existing natural scored-hit/audio, supported rest, automatic 3s same-world retry and saved OFF. iPad full-quality profile is independent, not desktop gate.
- No formal version bump or preview/production ref activation before root review of independently actual Green scope. Original formal release gate remains intact; version-matched showcase captures actual exact runtime and reviewed genuine gameplay, not a substitute for tests.

This document is a durable source inventory and acceptance plan only.
