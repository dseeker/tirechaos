# Building and deploying Tire Chaos: Reforged

The repository's primary game is now Godot. See the [complete browser and
desktop export guide](godot/WEB-DEPLOYMENT.md), [GPU playtest instructions](godot/GPU-PLAYTEST.md)
and [Godot documentation](godot/README.md).

The `godot/tire-lab` branch runs a staging workflow with full native gameplay
regression and actual exported browser smoke tests without replacing Pages.
Production deployment runs only from `main` after that workflow succeeds.
The original site remains live until a validated new Pages artifact deploys.

Previous Babylon project source is recoverable from the original commit history
and archived legacy branches. Keep the desktop Forward+ source and Web
Compatibility staging separate. Do not commit generated WASM/PCK/executables,
engine binaries, build/QA caches or player saves.
