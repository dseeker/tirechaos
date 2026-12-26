# Mechanical fittings: WIP API and geometry

Base 72beff0. Independent from cosmetic style (style 0/1/2), existing
optional arcade ability slot (which includes a legacy ability named
ice_studs), save schema, and clean campaign. Each of the 15 actual real
career tire classes has fitting level 0 (stock) and two unique alternatives
(level 1/2), giving 9 combinations per class and 135 overall with three
livery styles. **No production UI or actual gameplay body integration yet**;
this is the source-level contract for that integration. No settings,
progression, score, records or stock stat changes.

## Selection and permission
- `TireFittings.level_catalog(tire_id)`, `id_for_level(tire_id, level)`,
  `level_for_id(tire_id, fitting_id)` give three entries per class.
  Unknown or incompatible choice fails closed. Keep cosmetic level independent.
- `allowed(id,tire_id,progress,mode,recordless)` requires the existing
  genuine mastery unlock (all six clean stages ≥2 stars), actually earned
  tire, and explicit recordless Practice, Explore, or mastery-replay lane.
  Stock remains neutral. Ordinary scored Mastery is blocked for mechanical
  fitting changes to avoid contaminating existing records. An ephemeral
  Explore profile is not proof of mastery; pass the actual earned profile,
  not fabricated progress. Preview geometry may be displayed even locked.
- `resolve(...)` returns normalized fitting ID and denial state. Revalidate
  at actual launch and freeze choice through each attempt. Do not mix with
  another functional ability until combinations are explicitly tested.
- `adjusted_spec(stock,id,progress,mode,recordless)` duplicates stock and
  changes only mass and bounce when authorized; `ring_inertia(stock,
  stock_inertia,id,progress,mode,recordless)` adds the added ring mass
  exterior inertia. Caller uses original stock once (not mass-adjusted twice).
- `grip_multiplier(...,surface,...)` multiplies actual existing tire ×
  world traction, never applies to hazard protection (water/lava unchanged).
- `yield_energy_multiplier(...,material,tread_contact,...)` optional
  game-only contact area proxy: studded crown tread, explicitly classified
  brittle wood or thin sheet metal, 0.90 of material's existing yield
  energy. Use only a measured solver impact energy, never direct damage,
  collision impulse or score adjustment; never applies to generic solid
  rock/steel, living targets, sidewall, or clean career. **Not wired into
  target thresholds** until actual contact classification and QA are ready.

| Mechanical ID | Added mass | Bounce multiplier | Main traction effects |
|---|---:|---:|---|
| stock | 0% | ×1.00 | unchanged |
| snow_chains | +9% | ×0.84 | ice ×1.45, snow ×1.26, basalt ×0.85 |
| ice_studs | +3.5% | ×0.94 | ice ×1.48, snow ×1.12, basalt ×0.84 |
| reinforced_tread | +14% | ×0.88 | basalt ×1.15, dirt ×1.09, ice ×0.88 |
| traction_lugs | +6.5% | ×0.92 | grass ×1.20, dirt ×1.28, ice ×0.79 |

These are game design modifiers, not real equipment certifications. Added
mass at actual tire radius changes true translational and rotational energy.
For instance actual SUV stock 19.05 kg, bounce .25, axial inertia 1.987097
kg m²; chains => 20.7645 kg, .21, 2.264856 kg m², ice friction .36975
vs stock .255. At same measured speed a heavier tire carries more momentum;
no scripted extra damage. If launch energy is fixed, heavier equipment may
launch slower. Runtime should retain existing physical launch energy logic.

## Geometry
`build_visual(fitting_id,tire_id)` returns actual Node3D with one batched
MultiMeshInstance3D, radius/width/bead and rounded meridian seating derived
from actual CareerTireArt local Z axle. Rounded alternating metallic chain
links, blunt studs, broad dark rubber reinforced shoulders and cleats; class
diameters, widths, meridians, counts and placement vary. No collision or
separate hidden harm logic; no modification to livery mesh or material.
This is stylized game art, not physical instructions. Preview native image
and body-attached rolling integration await actual QA.

## QA
Godot 4.8 headless `--path godot --script tests/tire_fittings_qa.gd`:
18/18 assertions, 30 computed real stock-based fitting alternatives,
all 600 earned gate combinations plus fresh-profile rejection, all actual
batched visual resources, 135 possible independent style/fitting selections.
Synthetic in-memory mastery fixture is expressly a policy test, not earned
playthrough. No save mutation. No renderer/physics simulation was run.
Output FIT_STATS reports computed mass/inertia, bounce and ice/snow friction
for each actual class. Verify genuine Jolt launch energy, measured impulse,
physical rest and unchanged clean career after runtime hookup, plus native
same-pose previews and full record isolation before shipping.
