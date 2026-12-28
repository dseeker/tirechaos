# v0.4.5-preview candidate — interaction correctness

This is a narrow correctness candidate, **not an already published release**. The verified public baseline is [v0.4.4-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.4-preview), exact commit `15a0b5ebff14b8da39f59de5697b0ecbb8f35e71`, [production workflow](https://github.com/dseeker/tirechaos/actions/runs/52358912996). All nine production jobs, 273 native suites, 7,688 assertions, 100 independent trace validations, actual browser play, Pages and all three desktop packages passed. The published Windows, Linux and Apple Silicon asset bytes were independently downloaded and matched their public and build-time SHA-256 digests. Cross-export does not establish a macOS launch or hardware performance.

## What's changing

- **No unintended launch on navigation or focus interruption.** An unreleased launch charge no longer fires a tire when F8, Escape, settings, Tab or a change of focus interrupts the HUD. A new explicit input still launches normally. No physics, score formula, ordinary records or mode layout changes.
- **Garage route clarity.** Separate LIVE and NEXT descriptions identify the active route and pending selection. Practice/dev clearly state no awards or records; returning without Load Mountain does not apply the proposed route. Existing progression, profile, livery, fittings, rendered cards and Studio assets are unchanged.
- **Camera numerical stability.** Avoid an invalid normalized-axis warning when ground-heading vectors are nearly collinear. The normal camera path, manual views, score and physical route remain unchanged; this is not a new visual effect.

All are narrow correctness fixes, not settings-controlled art or gameplay experiments. No held visual default promotion, new optional trial objective, Ultra, source tire art, compact Garage or other independent review branch is included.

## Focused evidence on the integrated source

- Combined actual headless three-fix gate: 323 assertions across real modal charge interruption (51), ordinary timing HUD (27), standalone mode timing integration (14), current formal navigation (171), normal camera result/ground heading (12) and Garage live/pending route context (48). Complete comparison logs match the previously verified independent/current formal witnesses; the historical camera warning count fell from 2,271 to zero, with the same actual body, camera positions/bases and score.
- Three new native registry test entries appended without changing any of the original 273 suite tuples, order, existing flags, trace policies or wall budgets. The complete registry now contains 276 suites. Actual isolated execution of the three appended suites through the updated runner passed 111 assertions (overlap with the focused proof), including the explicit camera warning/trace witness.
- These are actual local headless source results, not a new native rendered/actual browser release gate. The previous v0.4.4 public artifact is still the release baseline.

## Required release gate

Run the unchanged standard complete 276-suite native registry, actual exported browser natural gameplay and terminal/retry, and verified Windows/Linux/Apple Silicon package jobs on this exact versioned source. Do not waive failed assertions or substitute a staged terminal. Promote only after the full preview gate is green, then verify the exact production run, public Pages, immutable version tag and all three published platform file hashes. Preserve the existing release workflow and optional visual work independently.
