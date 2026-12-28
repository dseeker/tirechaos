# Stop accidental shots when navigation interrupts an unreleased charge

Narrow correctness fix to the shared timing HUD. Default on in this source candidate; no feature flag is required for preventing an unintended launch. No route, camera implementation, UI arrangement, solver, score, settings, asset, or profile changes.

## Reproduced on current published source

Physically hold the launch charge button while the shot is still AIM (no body created), then use F8 main menu in Curling, Escape pause in Golf, or F12 settings in Golf. The previous shared BaseButton button-up signal fires when the modal freezes or changes focus, causing the launch before the player's physical mouse release. All three original actual pointer cases changed shot 0→1 while the modal opened, even though no actual release had occurred. Returning from the overlay resumed an unintended shot. The standalone tire dropdown's Escape behavior was already correct.

A separate legal pointer/keyboard probe also verified the adjacent real focus-loss case on the exact published source (the first pause-only guard still reproduced it): hold the charge with focused keyboard Enter, press the mouse on Main Menu while still holding Enter, and BaseButton emits button-up at focus change *before* navigation pauses. Therefore merely checking the paused flag is not sufficient. The final fix tracks focus at the beginning of a real hold, cancels when that originating focus is lost, and also cancels on pause or window focus loss. A paused or detached HUD cannot emit a launch from a release or manual action. Cancellation clears pending charge/drag state but retains the latest displayed speed/aim/offset. No fresh shot fires without a new explicit real release/manual action.

## Actual local headless proof

- 51 actual input/camera assertions: F8/Escape/F12 interruptions cancel before physical release; returning leaves AIM and shot 0; actual aim and power drags stop at menu opening; keyboard Enter-held mouse focus loss cancels before pause; actual Tab focus navigation cancels; fresh normal keyboard or pointer hold/release and the accessible manual launch button each launch exactly one real body. No hidden launch when the same physical mouse/key release arrives behind a modal.
- Running separate fresh physical bodies: Escape freezes actual body position/velocity and camera; C behind the modal does not change it; resuming permits physical run and C cycles camera without resetting the shot. Actual release traces contain one launch in each fresh deliberate session, none during the initial popup/drag-only session. These interruption probes intentionally end their fresh runs early; ordinary completed results are validated separately.
- Existing normal shared widget tests (27), actual Bowling/Ring timing integration (14), all-12-card actual focus/navigation graph (152), and actual READY/RUNNING/RESULT overlay and return behavior for Bowling, Curling, Golf (20 each) preserve complete baseline logs byte-for-byte. All six regressions passed, for 304 total candidate assertions. The all-12-card focus fixture is not a new full all-12-terrain scene-load or rendered-camera gate.

Actual rendered native and Web qualification remains separate. This patch is source-only and does not change release or main.
