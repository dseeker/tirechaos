# Independent combined class tire source review (eight classes)

Four existing class-pair source branches combine without replacing their genuine licensed assets, authored shape functions, nominal physical metadata or independently reversible choices:

- **Bicycle:** `--tire-bike-source-v1`; `--no-tire-bike-source-v1` reverses.
- **Industrial pneumatic:** `--tire-industrial-source-v1`; `--no-tire-industrial-source-v1` reverses.
- **SUV and quarry loader:** `--tire-loader-suv-source-v1`; `--no-tire-loader-suv-source-v1` reverses.
- **Wheelbarrow and tractor:** `--tire-farm-source-v1`; `--no-tire-farm-source-v1` reverses.

All four default OFF. IDs are disjoint; no mixing of class-specific sources or effect on the seven remaining tire classes. Each individual source class and its exact photo/shape data and attribution remains unchanged. One selected small tread atlas and at most one class-specific photo texture is bound to the existing shared material; shared shader parameter slot avoids three duplicate sampler units on WebGL. Each earlier source-specific shader gain is preserved; farm pair retains its existing licensed photo atlas.

This source-only combination does not change physics, collision data, career, liveries/fittings, controls, score or saves. The existing actual scan physical channels remain, with class-related image luminance only; not calibrated individual material scans. See source notices and individual review docs. Geometry/material routing tests cannot establish actual game photorealism; actual native and Web visual A/B and runtime fitting/launch gates are still required before release.

## Local exact source gate

Run `godot --headless --path godot --script tests/pair_source_probe.gd -- [flags]` and capture the logs named baseline, bike, industrial, loader-suv, farm, all, no-bike, no-industrial, no-loader-suv, no-farm, all-negative. For each no-* sample, enable all four then explicitly negate only the target. For all-negative, enable and negate all four. Repeat the probe on each historical standalone pair with its single flag and `--pair-reference-group=bike|industrial|loader_suv|farm` (copy only this diagnostic into that isolated checkout), saving reference-bike, reference-industrial, reference-loader, reference-farm. All logs use the -probe.log suffix. Run `python godot/tools/validate_tire_pair_sources.py <log-directory>`. The original `tests/career_tire_art_qa.gd` must also pass unmodified. This exact source gate is separate from required rendered game testing.

