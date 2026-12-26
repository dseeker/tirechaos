# Ordinary environment quality tiers now budget actual renderer effects

The native graphics setting previously adjusted resolution, antialiasing and shadow maps, but every ordinary detailed MountainWorld retained its authored SSAO, SSIL, volumetric fog and glow even in Performance. This change captures those actual effect enables **after** ordinary Irish, Highland, Dolomite and Caldera-specific daylight overrides (and optional art experiments) and responds to live PlayerSettings changes. The two ordinary legacy alpine paths also use this policy; the true surveyed Swiss/Everest paths have their own explicit daylight candidate.

| Tier | Authored SSAO | Authored SSIL | Authored volumetric fog | Authored glow |
|---|---|---|---|---|
| Performance | Suspended | Suspended | Suspended | Caldera only |
| Balanced | Preserved | Suspended | Suspended | Preserved |
| High | Preserved | Preserved | Preserved | Preserved |
| Ultra | Preserved | Preserved | Preserved | Preserved |

"Preserved" never turns on an effect not authored in this world. The native low-detail scene remains low-detail even when the graphics menu is changed to High. Caldera keeps its authored glow at the lowest tier so the molten lava retains its visual identity; its emission and plume particles remain unchanged at every tier.

The policy changes only effect-enable booleans. It does not change HDR image/sun, camera settings or tonemap, shadow profile, ambient or fog density/color, effect radius/intensity, terrain, material, particle count, physical collision, scoring or progression. The existing altitude-based sky updates keep the authored near-fog parameter current even while the lower tier suspends rendering, avoiding a stale value when High is restored during a run. Native Compatibility and WebGL keep their existing budgets. F7 now includes both current and authored ordinary environment effects, instead of only the requested quality label.

## Gates

- `godot --headless --path godot --script tests/ordinary_outdoor_budget_resource_qa.gd`: real resource and settings fixture with varied authored subsets, repeat-registration, exact numeric invariance, and explicit renderer boundary checks.
- `godot --headless --path godot --script tests/ordinary_outdoor_world_qa.gd`: invokes actual production lighting on all six ordinary biomes, including the Dolomite/Caldera calibration (without constructing gameplay geometry); checks resource states and source photometric values at all live tiers, initial low-quality reload and altitude update.
- The flags directly suspend the expensive GPU screen-space passes and near-field fog volume, but do not imply a particular FPS improvement. Measure actual render times and image motion on a GPU-equipped system at each tier, and retain actual WebGL playtest verification before release.
