# Optional horizontal ultrawide viewport review

**Native:** pass `-- --ultrawide-review`. `--no-ultrawide-review` wins. **Web:** add `?ultrawide-review=1`. Restart/reload without opt-in to restore the original project behavior. No setting or preference is written.

The existing project retains its 1600×900 logical base, Canvas Items stretch mode, and default aspect policy. The optional early autoload uses Godot's documented [runtime stretch aspect](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html#stretch-aspect), specifically [Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT](https://docs.godotengine.org/en/stable/classes/class_window.html), instead of changing the project default or using nonuniform IGNORE stretching. At wider window ratios the logical width expands while height and uniform UI scale are preserved; narrower windows retain black bars rather than widening/stretching art.

The existing Camera3D [KEEP_HEIGHT (Hor+)](https://docs.godotengine.org/en/stable/classes/class_camera3d.html#enum-camera3d-keepaspect) projection naturally reveals a wider horizontal field without moving the camera or changing its authored vertical FOV, exposure, physics, launch rules, world geometry, or camera director parameters. The existing HUD, garage, mode hub and Avalanche are laid out by their original viewport-responsive logic. This candidate does not include unrelated HUD visual review or change a stored preference/registry; those remain independent.

A wider viewport necessarily changes horizontal culling and screen-space effect/sample coordinates, and may cost additional rendering work. Actual native and browser visual, keyboard focus, pointer launch, map and menu-navigation checks are required before promotion. It is intentionally opt-in and not a promise of performance or full platform validation.


## Optional mode-hub image framing refinement

Actual 1680×720 Web review revealed that the existing aspect-cover hero image can cut off the tire crest at the 2100×900 logical canvas. The original, unchanged `career.webp` is 1280×356; the wider card's effective aspect-cover crop showed only about source y79–277, while the top of the tire is around y62. The optional right-anchored hero art region is capped at five times its measured card height, preserving the original art, existing gradient and drift while leaving the responsive card, text, controls and navigation untouched. The negative flag, absent flag and ordinary 16:9 canvas retain their original full-card anchoring. This is a separate source-only refinement pending a real rendered comparison; no new gameplay, projection or input change.
