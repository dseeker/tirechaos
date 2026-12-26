# Navigation, focus and state acceptance

Scope: PRODUCT-QUALITY-BACKLOG UX-01, all 12 actual hub destination paths. This pass only changes the common UI controllers and test infrastructure, not mini-game launch physics or progression.

## Defects corrected

- Hero Down previously linked directly to card 02, bypassing visually first Free Exploration. Directional navigation now follows the responsive row/column arrangement, with explicit boundaries; Tab/Shift+Tab cover all twelve cards plus Return without leaking focus to gameplay.
- Pause and Settings previously hid the active control without restoring its underlying focus. Settings now restores its exact preceding Hub/Pause control and labels its return action accordingly; the pause/menu restores the previous gameplay focus when valid. Clicking the main menu no longer leaves that button focused and able to consume the next Space.
- Settings now traps Tab among actual interactive controls (excluding numeric readout labels), forwards vertical focus while preserving native slider/dropdown adjustment, and closes a visible dropdown on Escape without leaving Settings.
- Opening the global hub while a separate map/garage/settings modal is open is rejected. Existing pause and slow-motion state remain intact when resuming.
- The developer runtime fixture now checks all twelve actual available cards, including the Free Exploration scene, rather than expecting the superseded eleven-card menu.

Related source audit: local direct Escape handlers in TireTrials, AdvancedTrials, Creator and Lab bypassed the canonical career route if invoked; TireTrials footer incorrectly advertised ESC campaign. These changes are handled separately by the mini-game owner to avoid overlapping gameplay work. Global Escape should open Pause, F8 Modes, F12 Settings, and explicit return should go through ModeNavigation.

## Evidence and how to reproduce

- `tests/navigation_focus_qa.gd` runs in the **real project, with actual production autoloads, fonts, scene resources and UI controls**, but does not instantiate any game world. Its tiny scene adapter exercises each actual destination card's same-mode return path while retaining a test state/score; the test does not claim gameplay or new-scene loading from that adapter.
- 140/140 assertions passed in the full-project no-world UI run. Same isolated UI fixture with prior exact 0473318 scripts had 58 failed assertions (many are explicit focus graph, not separate consumer-visible incidents). Corrected fixture 140/140.
- Actual keyboard events exercise Tab/Shift+Tab, directional focus at logical widths 720/1000/1600/2200, stacked Settings/Pause/Hub, dropdown Escape, and modal focus restoration. Actual developer runtime QA 17/17 with all twelve cards.
- `tests/universal_mode_navigation_qa.gd` now additionally checks actual game entry READY/AIM/PLANNING, per-mode pause/settings/focus, real state/score preservation, same-mode card return and normal hub navigation. Full scene matrix still needs to run on the combined candidate.
- `tests/navigation_result_states_qa.gd` provides separate bounded genuine launch / running / resulting / READY continuation tests for each actual mode, using only existing game launch/advance controls and no injected physics or score. This is a new harness, source parsed; full real runtime execution pending. The mode index is the hub's zero-based displayed number.

Commands, using isolated user data:

```sh
godot --headless --path godot --fixed-fps 120 --script tests/navigation_focus_qa.gd -- --low-quality
godot --headless --path godot --fixed-fps 120 --script tests/universal_mode_navigation_qa.gd -- --low-quality
godot --headless --path godot --fixed-fps 120 --script tests/navigation_result_states_qa.gd -- --nav-result-mode=2 --low-quality
```

The full visual capture acceptance still requires actual native/browser resolution and input checks on every scene and screen. A responsive focus-graph pass is not equivalent to a visual clipping, gamepad, gameplay balance or desktop GPU pass.
