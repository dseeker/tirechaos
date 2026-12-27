# Input Helper 4.7.0 — pinned runtime only

Upstream: [Nathan Hoad's Input Helper](https://github.com/nathanhoad/godot_input_helper/tree/ccfad58f7eea997e3d4f0903dcac9212da2b2208), tag `v4.7.0`, commit `ccfad58f7eea997e3d4f0903dcac9212da2b2208`. Original MIT `LICENSE` is retained. Exact upstream files are unmodified:

| File | Upstream Git blob |
| --- | --- |
| `input_helper.gd` | `06d70d3020b207a22b2dfb10205c3b8dcac035dc` |
| `input_helper.gd.uid` | `3286da8397566cd93c1320311b477b8c0588b67b` |
| `settings.gd` | `d4f48176f389c9594319e21782d452b142f48cd0` |
| `settings.gd.uid` | `5880d1b9a9aafdf312a93ac32f981c7cbe555f34` |
| `LICENSE` | `393b4deb7ff20ef8cbdc711f0e36fe2a862ecb80` |

Only runtime scripts are included. The upstream editor plugin, remote update checker, examples and C# wrapper are not vendored or activated. The separate Tire Chaos adapter is default off; an explicit `--input-helper-menu-prompts` enables actual active-device and mapped menu-label handling, and `--no-input-helper-menu-prompts` preserves the old presentation. No player mapping, gameplay action, haptic behavior, career or world data is changed. The controller prompt only describes actual menu navigation/selection; it does not claim controller gameplay or a cancel mapping that the game does not implement.
