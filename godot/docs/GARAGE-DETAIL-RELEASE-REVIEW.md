# Garage: True Scale and Detail View

## Player-facing change

The Garage opens in **True Scale**: the same standing human eye and 46° lens for every tire. The smallest bicycle tire is genuinely small and the ultra-mining tire genuinely enormous. No automatic per-tire zoom or gameplay-camera changes.

Choose **Detail View** to inspect the current tire's rubber, livery and fittings up close. The label explicitly says that the close-up isn't scale-comparable. Your selected tire remains physically unscaled; the camera alone changes. Choose True Scale again, inspect another tire, leave the Garage or reopen it, and the original fixed-eye framing returns. Previewing a locked style or fitting does not equip it, grant an unlock or change your saved profile.

- Mouse: click either view button.
- Keyboard: arrow to the view controls from the Style/Fitting tabs, select with Enter/Space. Return/Escape closes the Garage as before.
- Controller: D-pad between the two view controls and A to select the focused view. Held A is canceled on focus change, modal close, pause or window focus loss; stale release cannot trigger a new inspection. Existing broader controller menu accept/cancel mapping remains a separate known issue (project's built-in `ui_accept` only has keyboard events); this scoped adapter never alters global InputMap or gameplay input.
- Advanced rollback: `--no-garage-detail-view-review` (or Web `?no-garage-detail-view-review=1`) hides the new camera controls; default user availability on, actual initial camera always True Scale. Existing positive flag remains compatible. No new saved preference or career-state change.

Also fixes fitted-tire showroom floor seating: actual transformed preview-only fitting geometry, not stock tire bounds, supports the tire. 25/30 previous fitted variants protruded below the original floor by up to 118 mm. All 30 new variants seat at zero measured penetration. Gameplay fitting mass, grip, clearance and collider construction unchanged; preview-only metadata omitted from normal fitting construction.

## Actual rendered evidence and boundaries

[Native software-Vulkan run 52382981452](https://github.com/dseeker/tirechaos/actions/runs/52382981452) exact source `322d080a6a6ff07265768f9d6cefddb7280d5319`, 48 actual 960×540 PNGs verified with geometry/camera/fit/source material state and independently downloaded SHA256 `a3e4e0e8a3fa3a81628541dffa6ce3c1174ba8b0381addc2216ab50ef48ab785`. **Use original material arm A only** for this release design. The material B experiment was rejected (0.294–0.598 RGB MAE /255 and no meaningful visual gain); this candidate excludes that shader, flag and all material changes. No card updates. Actual previous pixel mask union threshold >12 against same camera real background measured small tire area increase: child stock 559→42,961 pixels (76.9×), custom+fitting 574→44,128 (76.9×); luxury stock 2064→63,009 (30.5×), custom+fitting 2065→63,191 (30.6×). Giant and fittings remain honestly large, the close-up can ease outward to fit. This is native software Mesa CPU Vulkan direct Studio readback, not native hardware, screenshot of gameplay, final interface screenshot or user GPU proof. Existing native render showed a clear visual benefit from Detail **without** changing the true-scale default.

This isolated release candidate makes view control available by default using tested source; actual pointer/keyboard/controller events in GUI fixture, unchanged physical mesh and previous real native direct Studio proof are separate evidence. All 45 original thumbnails and prior source art unchanged. Before wider production use require actual full native and Web GUI smoke, real controller hardware where available and independent user visual acceptance. No main/workflow/release changes in this branch.
