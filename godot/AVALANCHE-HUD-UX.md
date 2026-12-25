# Avalanche Chaos HUD — player-first layout pass

Before: the header occupied the full 1548 × 157 logical-pixel width (x26–1574, y23–180 at 1600 × 900). The lower toolbar occupied 1548 × 162. The universal Main Menu overlapped the old header. Those bars concealed the upper ramp and portions of the planning field.

After: separate compact title/status and score/activity cards at the upper corners leave the top-center map clear and reserve the universal F8 Main Menu. At 1600 × 900, the real layout measured a 405 × 74 title card (x14 y8), a 302 × 73 score card (x1284 y8), and a centered 1180 × 122 planning dock (x210 y764). Map, tire count, release pattern and obstacle selection have a distinct setup row; budget, clear/example/save/load, preview and emphasized release are accessible without a full-width header. Planning instructions and previews remain visible; map information remains available on the dropdown tooltip. During countdown and live storm the dock contracts to a short bottom-right control strip, with a clickable camera button plus C keyboard control, and the highlight control only appears in results. Results expose coverage, efficiency, style, best, burst/hazard and achievement details in the compact results dock. The web settings button is placed in Avalanche's upper right rather than the center of the playfield; other modes are unchanged.

No physics, placed-object budget, map layout, release pattern, score calculation, tire pool or replay behavior is changed. The UI uses existing game actions and centralized menu. Clicks within status/dock/menu/settings are guarded from incidental object placement; the grid ghost hides behind controls.

## Verification

- Actual Godot Viewport layout checks across 1600 × 900, 1280 × 800, 1920 × 810, and 1280 × 720: corner cards within viewport, clear top-center corridor, no Main Menu overlap, dock compact and actionable controls in bounds.
- `tests/avalanche_hud_qa.gd`: 48 real GUI/physics assertions passed. Input events open the actual map popup and change region, clear/place/remove a real target, reject a HUD-area click, restore example, release 100 tires, cycle camera via C and button, open universal menu by mouse and resume with Escape, reach a real result, and return using New Plan. The headless GUI popup signal is observed directly; no simulated score or injected phase. Incorporated into the native campaign QA runner.
- Existing `avalanche_qa.gd`: 32 assertions passed, genuine 100-tire run score 4774 with 31 scored target contacts, finite physical states, correct coverage and efficiency, and working replay/reset.

Headless layout and game checks are not a GPU visual proof. Native software renderer screenshots are a separate real-scene review of the before/after composition; actual hardware appearance and performance are not certified by them.
