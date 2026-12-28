# Garage inspection: explicit Detail View (held review)

**Source-only candidate**, default disabled. This is not a released feature or a rendered visual approval. Enable with `-- --garage-detail-view-review` on native test builds. Explicit `--no-garage-detail-view-review` wins. The equivalent source Web query uses `?garage-detail-view-review=1`; `no-garage-detail-view-review=1` wins, but actual exported Web input and pixels still need review.

True Scale is the existing default: unchanged human-eye height **1.65 m**, fixed camera distance, **46°** lens and one-to-one mesh scale. Select **DETAIL VIEW** explicitly to inspect the currently displayed tire, with an honest **NOT SCALE COMPARABLE** indication. Camera position is computed from the actual mesh envelope and existing showroom yaw range. It uses the same fixed lens, holds distance while the player changes Style/Fitting independently, and reserves room for fitting geometry. The largest tire can be framed slightly farther away than True Scale to expose the full fitting envelope. A new tire, Return, Escape/other modal close or a viewport too narrow for the chosen framing returns to True Scale. There is no profile persistence, automatic per-tire zoom or gameplay-camera change.

## Measured local proof

Actual Control input using real pointer events and keyboard ENTER at 1280×720 and 1920×810; separate local composition with the held compact layout candidate at 960×540 (not part of this source commit). Each viewport passed the 11 explicit behavior checks, including independent locked previews, no save/spec changes, actual Return and modal Escape closure. Escape uses a fixture adapter with the unchanged production `descent.gd` modal close expression. This does not claim full rendered input/pixel approval.

Observed underlying view size: 566×330 standard, 484×330 wide, 481×150 compact-composed. All 15 tires × 3 real fitting/livery variants × 3 measured viewports produced 135 actual camera projection records. Real support bounds were tested across orbit endpoints, minimum frame edge margin 14.48px, no scale/lens/floor changes. Child bike size 21.40→195.68 projected px standard (9.14×); compact child 9.73→88.95 px; adult 34.18→197.75 standard (5.79×). Largest tire 215.52→187.36 standard, intentionally wider envelope framing. Physical dimensions are not altered. Baseline True Scale ratio remains 10.068971.

The compact layout and Detail View are independent feature flags. The combined 960×540 source-only fixture proved both controls fully visible; the small inner viewport is a consequence of the existing compact layout plus the additional controls, not a production resolution claim. Compact short viewport is 150 px high instead of the previous 210 px; improve visual control arrangement in a separate pass if actual rendered review finds the reduced area unacceptable.

## Remaining qualification

- Actual rendered native Forward+ and Web/Compatibility on the same candidate, including real users toggling both controls, alternate viewport size and fitting inspection. Compare true-scale default to release unchanged.
- Keep a separate typed registry key if this is integrated later; do not activate by default before actual rendered qualification. No hosted dispatch, profile migration, assets, cards, gameplay physics or release change in this proposal.
- The unrelated footer practice-picker/live-career status wording mismatch remains a separate UX issue. This candidate does not change it.
