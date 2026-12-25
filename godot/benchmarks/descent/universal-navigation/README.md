# Universal mode navigation
The Windows preview playtest exposed that Avalanche hid its campaign link during planning, and other modes used inconsistent Escape behavior. The persistent ModeNavigation canvas layer is always available, across all 11 mode scenes. Click MAIN MENU or press F8 to choose a mode; Escape opens a pause menu with Resume, Restart this mode, Mode selection, and Settings. Opening either overlay pauses the tree without deleting current play. Selecting the current scene or Resume preserves it. Selecting a different mode or explicit Restart resets inherited slow motion and pause, preserving persistent player settings and progression. The alternate next-gen campaign remains selected when visiting other modes. In browser the duplicate campaign-only button is removed and the global Main Menu is available; native/browser status QA observes the actual global selector.

Run with a clean save:
```
python3 godot/tests/run_campaign_qa.py --out /tmp/navigation-qa --jobs 1 --only universal_navigation transitions
```
The dedicated headless test uses actual mode cards, click signals and input events, enters every installed scene, checks pause/resume, F8, direct switching, active Avalanche navigation, explicit restart, settings layering and the next-gen return path. No GPU visual or pointer-click-position claim is made by this test.
