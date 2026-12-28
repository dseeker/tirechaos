# Camera status and film preview presentation (no rendering behavior change)

The next-gen career HUD formerly replaced the camera badge after computing the real surface and slow-motion cues. The single badge formatter now preserves the actual camera/mode, surface on a running tire, and current slow factor; READY/live state clears stale cues. Actual existing vector HUD font fits long labels within the same identity ribbon, with no new large panel. Add `L OPTICS` to the existing camera/pause/audio footer.

Film checkbox remains a **saved requested preference**. Actual existing scene optics gate (L), quality, comfort, strength, and explicit launch/per-kind flags determine the displayed availability explanation. Compatibility/Web supports reduced grade, not physical focus or motion blur; native Forward+ High/Ultra can preview selective physical focus and motion blur on supported shots. Native physical focus is independent of the scene overlay switch. UI no longer implies checking the box itself forces visible Web grade. No default, renderer/shader, gameplay, physical camera state, saved values, or effect enable/disable behavior is changed. L is the existing scene-only overlay action, not a new feature activation.

Actual Godot 4.8 headless UI controls/label fixture exercised 112 assertions across six explicit capability/flag arms (Forward+ capability and Compatibility, each default/explicit launch-disable/focus-only), actual default L gates, real overlay gate change, actual checkbox/visible geometry, existing preferences, comfort/strength/quality labels, real font bounds across all four mode/nine camera/seven surface labels, correct legacy and live/READY/slow text and unchanged simulation clock. Existing exact persisted film preference/reload/restore/unpause fixture passed. The environment had no display/Vulkan device; isolated dummy X11 setup failed to establish sockets. Therefore these are actual UI controls and policy-state/geometry tests, **not native or Web rendered pixel qualification**. A real renderer can run the same fixture without explicit `--qa-capability-*` flags later. No hosted dispatch.

Example isolated headless control tests:

```bash
for capability in forward compatibility; do
  godot --headless --path godot --fixed-fps 30 \
    --script tests/camera_hud_settings_truth_qa.gd -- --qa-capability-$capability
  # Also repeat with --no-film-look and independently --film-focus.
done
```

Source base published `6ec0c924`. Three runtime files also differ in pending `5546a0e1` by independent work, but exact fetched 5546 blobs independently verified and this runtime patch passed `git apply --check` and actual apply to isolated copies (not modifying that branch). Optional later `CinematicHUDArt` has its own footer/width path; this base candidate does not include that separate source and must be reconciled in its own integrated visual review.
