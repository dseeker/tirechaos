# Tire Chaos: Apple Silicon preview

This is a native Godot 4.8 arm64 macOS release-template export of the same
desktop-first career, not the browser build or an Intel/Rosetta binary. It keeps
Forward+ and Jolt. It is intended for Apple Silicon Macs (M1 or newer),
macOS 13 or later; macOS 14+ is recommended. These are platform targets,
not tested minimum performance requirements for this game.

1. Download the ZIP, compare its SHA-256 with the separately provided checksum
   (Terminal: shasum -a 256 TireChaos-macOS-arm64.zip), then extract with Finder.
2. Move TireChaos.app into Applications if desired. Keep the included licenses
   and build information.
3. Double-click the app. It has a built-in **ad-hoc signature**, not an Apple
   Developer ID signature and not notarized. macOS Gatekeeper may block it.
   If you trust the source and verified the checksum, use Apple's per-app
   Privacy & Security Open Anyway option if offered. Do not disable Gatekeeper
   system-wide. See [Apple's guidance](https://support.apple.com/en-us/102445).

Export and archive validation check the actual arm64 Mach-O executable,
executable permission, embedded ad-hoc signature structure, app metadata,
included Godot project pack and ZIP integrity. This does not constitute a native
Mac launch, notarization, macOS code-signing trust validation, graphical,
audio or performance test.

## Build locally or through CI

Install the checksum-pinned Godot 4.8-stable Linux editor and macOS template
archive (see tools/install_godot_ci.sh). Run from the repository root:

    bash godot/tools/build_macos.sh /absolute/output/directory

The dedicated macOS preview workflow only uploads CI artifacts. It never
publishes GitHub releases or changes existing Windows/Linux checksums.
The script imports ETC2/ASTC textures and derives the numeric bundle version
from godot/VERSION within a temporary copy of the exact committed source only.
Native Windows/Linux and Web exports remain unchanged.

References:
[Godot 4.8 Mac exporter](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformmacos.html),
[export instructions](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_macos.html),
[system requirements](https://docs.godotengine.org/en/4.8/about/system_requirements.html).
