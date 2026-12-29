# Native Hub owner / Settings topmost handoff (held source only)

Direct parent `b7ec39e39521588c0b9871e6a8b181c3a096882b`, tree
`322399aa998c42734958ab166666448083735f82`. Previous native Hub pilot
owner/policy isolated actual 38/38 is evidence for its own geometry fixtures
only. This source is not parser-tested, full-game tested, physical iPad
tested, exported, signed, or public. No Web portrait/safe-area branch is
included.

## Narrow risk and contract

The existing pilot registers on a visible Universal Hub and unregisters on
pause/resume/scene departure. PlayerSettings is a separate full-rect STOP
overlay; its existing Return label even distinguishes a still-visible
underlying Hub. Native Hub's current callback checks nav Hub/menu visibility,
not that the actual Settings panel overlays it. A native same-size inset or
rotation while Settings is topmost could let the underlying Hub's deferred
layout callback cancel current Settings gesture. This is a source-lifecycle
risk, not an observed physical iPad failure.

Only the original PlayerSettings.toggle_menu actual panel open/close path
is used. No new Settings owner, no second safe-area registration, no new
profile/default, no user preference, geometry/quality/renderer, gameplay,
save, input emulation or asset change.

* On native iOS only, call the original nav before the actual panel.show().
  Suspend only an existing active nonfaulted explicit-review Hub owner,
  exact PlayerSettings panel instance in tree, initially hidden, and visible
  actual Hub/menu. Unregister through existing owner, restore its owned
  baseline while Hub is still the topmost modal. Record exact Settings
  instance ID and current scene ID only after owner is inactive, no fault,
  snapshot offset and actual Hub shell offsets equal prior baseline.
* On native iOS only, after actual panel.hide(), existing focus and pause
  restoration, call nav to resume only that exact recorded actual panel
  when it is hidden and in tree, same actual scene. Re-register only if
  current touch runtime remains requested and Hub still visible/menu open,
  pause hidden, Settings hidden, owner exists and explicit native-positive/
  negative conditions still permit registration. A failed/restoration fault,
  missing previous active owner, wrong panel, visible panel, scene handoff
  or already-cleared state cannot re-arm. Pause/resume/scene navigation
  clears the suspension marker.
* Existing binder callback refuses a visible actual Settings panel before
  its original _boundary cancellation. This is an independent fail-closed
  topmost guard; intended suspension is before panel.show (important because
  native owner unregister can need that callback to restore its offsets).
  Unexpected overlay paths are not permission to cancel unrelated touch.
* No Settings safe-area owner is introduced. Existing Settings layout
  remains unchanged until a separately reviewed explicit owner registration
  for its actual direct TouchSettingsSafeArea MarginContainer.

Runtime files intentionally changed, and exact stage pin replacements only:

* `godot/scripts/mode_navigation.gd` -> `a59d63ff7305064dbe7b20c48e3984779719ea4a`
* `godot/scripts/touch_first_controls.gd` -> `7e0e7e997c9f35e830d4988f72854a7f83b69ebe`
* `godot/scripts/player_settings.gd` -> `7a338374f898bfb76799364be1def7acc5520b55`

All original native full-quality renderer, ordinary Web/desktop preset
bytes, full native assets, device family and blank real owner identity
guard remain untouched. Existing explicit
`--native-touch-safe-area-review` plus actual non-headless iOS plus active
touch required; `--no-native-touch-safe-area-review` wins. Profile saved OFF
remains authoritative, including when native review is requested. No default
enable or signing. Separate packaging-log witness-only child may be reviewed
independently; this child contains no packaging workflow activation.

## Required separate test plan

1. Exact full source pin guard and actual strict parser. Native/headless,
   Web ordinary, explicit-negative and saved touch OFF actual menu flows
   through the existing Hub, Settings open/Return, original focus/order and
   actual settings callbacks. Confirm zero pilot owner on desktop/headless,
   explicit negative wins and ordinary saved OFF no owner; unchanged config/
   score/attempt/physics/renderer/controls. No fake platform, no synthetic
   claim of active native API. Keep original isolated owner 38/38 provenance
   separate and preserve all raw failures.
2. Actual physical iPad development build with authorized launch arguments
   (not distribution IPA) and exact explicit pilot positive. Open actual
   Universal Hub, require native API safe-area witness and actual owner
   active. Begin genuine touch gesture/rotation/same-size inset, open
   actual Settings through supported route, capture Hub baseline and
   applied offsets before, pre-show owner inactivity and exact baseline
   after. While actual Settings overlay visible, require no Hub writes,
   no underlying callback/owner and actual Settings Slider/toggle/Return
   operate only their original callbacks. Exercise Settings category and
   dropdown transitions, resize/orientation while held, no unrelated
   capture/charge/map/game action commit or saved settings corruption.
3. Actual Settings Return closes same actual panel, same scene: exactly one
   new Hub registration, current native safe area applied once from original
   baseline, no accumulated inset, no stale capture, old focus/Back/scroll
   usable. Reopen/close repeatedly, true safe-area change and no-op unchanged
   fingerprint. Verify no second owner; any fault blocks further registration.
4. Adversarial actual route or narrow explicit ownership fixture: attempt
   wrong panel instance or callback while same panel still visible, double
   close, initial Hub owner absent or faulted, external offset/restoration
   refusal, actual pause/Hub departure or scene handoff while Settings open,
   unrelated overlay, saved OFF and explicit negative. Native owner absent
   or retired stays absent; no restoration to someone else's offset; no
   layout mutation to unrelated panel or score/physics changes. Do not mask
   fault/relax physical targets.
5. Next independent scene owner, if required: register only actual topmost
   existing Settings content (full-rect STOP backdrop + direct
   TouchSettingsSafeArea), explicit identity/category-aware callback; no
   fake 44-point target, no two concurrent owners. Device-safe-area/rotation/
   Stage Manager, Settings Return/Back visible, true physical target sizes
   and actual launch HUD/all modes separately qualified before distribution.
   The Hub handoff source alone does not establish Settings safe layout.

A real owner Team/bundle, native Metal Forward+ device build, authorized
development provisioning and physical iPad are distinct future gates;
App Store metadata/signing/submission not performed.
