# Optional horizontal ultrawide viewport review

**Native:** pass `-- --ultrawide-review`. `--no-ultrawide-review` wins. **Web:** add `?ultrawide-review=1`. The Experimental Features menu also offers a default-OFF saved preference. Explicit launch or URL choices are session-locked and do not write preferences; an explicit negative launch argument wins. Saved changes and Reset apply only after the next application startup.

The existing project retains its 1600×900 logical base, Canvas Items stretch mode, and default aspect policy. The optional early autoload uses Godot's documented [runtime stretch aspect](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html#stretch-aspect), specifically [Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT](https://docs.godotengine.org/en/stable/classes/class_window.html), instead of changing the project default or using nonuniform IGNORE stretching. At wider window ratios the logical width expands while height and uniform UI scale are preserved; narrower windows retain black bars rather than widening/stretching art.

The existing Camera3D [KEEP_HEIGHT (Hor+)](https://docs.godotengine.org/en/stable/classes/class_camera3d.html#enum-camera3d-keepaspect) projection naturally reveals a wider horizontal field without moving the camera or changing its authored vertical FOV, exposure, physics, launch rules, world geometry, or camera director parameters. The existing HUD, garage, mode hub and Avalanche are laid out by their original viewport-responsive logic. This candidate adds only the startup-latched registry choice; unrelated HUD visuals, tire art, physics and career records remain independent.

A wider viewport necessarily changes horizontal culling and screen-space effect/sample coordinates, and may cost additional rendering work. Actual native and browser visual, keyboard focus, pointer launch, map and menu-navigation checks are required before promotion. It is intentionally opt-in and not a promise of performance or full platform validation.

## Source-only registry port

The early autoload handles explicit launch/URL selection, then the existing PlayerSettings canonical config and browser journal are read once before latching saved options. The adapter applies the cached startup request before viewport quality and menu creation. No live toggle, reload, or reset resizes the active viewport. Settings reports the actual adapter activation separately from the request.

Actual isolated headless native checks on the exact candidate source: eight fresh processes, 78/78 assertions (default, saved-on/off across restart, both flags with saved ON, QA capture lock, explicit positive, reset and public reload). Existing native player-settings QA 27/27 also passed. Actual non-headless Compatibility requires a renderer and was not run in this source-only lane; actual exported Web persisted/query behavior and renderer projection/input remain unverified. No new hosted run, default change or release.
