# Free Exploration atlas input and responsive layout

The atlas retains its existing real terrain sampling, physical placement,
full-circle launch controls and read-only career isolation. This pass only
changes the atlas presentation and input selection.

- Map zoom and Full Map remain below the fitted map. The right settings
  list scrolls independently; status and Confirm stay outside that list.
  A short viewport has an outer scroll fallback, and a narrow logical
  viewport stacks map and settings instead of overflowing horizontally.
- Mountain and tire selectors use same-layer explicit choice lists and
  previous/next buttons. They no longer rely on a native PopupMenu losing
  focus above the atlas CanvasLayer. The list has clear selected labeling,
  real buttons, scroll/focus handling, and an explicit Back action.
  Scrolling does not emit an item choice. Programmatic select remains
  silent; deliberate user selection emits the existing item_selected event.
- No changes to map geometry, tire specs, seating, collision, launch,
  career scores, rewards, unlocks, records or save behavior.

The native diagnostic at source 66f824 showed the zoom/footer physically
clipped at 1280×720, and the previous tire popup did not remain open
after a real X11 click. That diagnostic is not proof every user's native
hardware behaved identically. The new selector eliminates that window
dependency. The original headless physical foundation/region fixtures are
kept, plus a focused responsive layout and selector contract.
