# Whimsical regional targets — opt-in WIP
Use `--whimsical-targets` (not promoted to stable or default). The fictional
holiday/expedition props are original authored silhouettes and materials,
not real surveyed locations, brand models, or extra real wildlife:

| Stage | Actual new physical prop | Assembled kg |
|---|---|---:|
| Irish Meadows | Upright piano with keys, cabinet, supports and pedals | 88 |
| Irish Meadows | Giant yellow vinyl parade duck (not an animal) | 2.8 |
| Irish Meadows | Runaway cheese wheel with wax-colored faces | 12.5 |
| Highland | Giant open porcelain cup, separate saucer and handle | 19 |
| Highland | Unbranded red telephone box with pane/frame geometry | 94 |
| Dolomites | Uncoupled cable gondola cabin, windows, cabin frame | 132 |
| Dolomites | Giant hiking boot with sole blocks and lace geometry | 21 |
| Caldera | Oversized inert lava lamp | 24 |
| Caldera | Giant frying pan and comic fried-egg prop | 41 |
| Swiss | Snowman with hat, carrot, coal and stick components | 26 |
| Swiss | Giant ski goggles with frame, lenses, strap | 8 |
| Everest | Grounded fictional research weather balloon and ballast | 11 |
| Everest | Abandoned research pod with window, supports, antenna | 105 |

The existing 102-recipe index is unchanged. Earlier ordinary geographic
catalog QA verified actual 102 ordinary placements; the measured Swiss
field source still used generic rocks/ski crates/chalet crates/resort
barrels, and the measured Everest field has explicit expedition recipes.
This branch does **not** claim all old 102 appear in every measured map.
These 13 are additional distinguishable authored silhouettes, not names
or palette substitutions. All use actual component meshes and matching
box/convex-hull colliders, actual finite assembled mass, normal existing
contact/score paths and one stable logical hit target. No new points,
tire force, fabricated contact, broad scoring rewrite or forced route.

For ordinary MountainWorld, at most 2–3 extra sites per stage follow
existing immutable target geography with independently seeded nearby
offsets. Reject actual out-of-bounds, lava, water/ice, steep slope,
near-launch, terrain support-spread and target/scenery occupancy conflicts.
Original target IDs/positions are retained. Clear lanes remain open; the
duck is in the Irish field when there is no real water site, not a
fictitious pond. Existing small ordinary targets remain available for
small tires; heavier props need appropriate incoming mass and energy.

For measured Swiss/Everest streaming, choose two already-registered
equipment sites per region where the full compound target can be seated
on sampled actual terrain, >=60m apart, preserving existing category,
target ID and site count. Everest only replaces duplicate recipe
occurrences, never a unique earlier equipment type; magnetic mastery
keeps its existing steel crate behavior. Physical bodies have compound
matched hulls and real mass and use the existing streaming, unpark,
movement and hit logic. No fixed row/rail, no pre-injected velocity.

Actual headless test `godot --headless --path godot --script
res://tests/whimsical_target_qa.gd --fixed-fps 120 -- --whimsical-targets`:
25/25 assertions. All 13 actual mesh/shape recipes have 6–36 distinct
components and exact finite mass; actual ordinary MountainWorld terrain
height/normal functions and original target generator create 3/2/2/2/2/2
separate physical nodes across six ordinary geographies, preserving all
previous target IDs and count plus additions. Matched node meshes and
collider count/mass verified. In an isolated actual Jolt rigid fixture a
25kg wheel-shaped sphere moving at 10m/s genuinely contacted and moved
the 26kg snowman 2.71m. Registered-equipment selection and real compound
rigid spawn verified with two separated fixture sites. Whole measured
Swiss/Everest actual stage integration, natural launch contacts, actual
game breakup trajectories/sounds, visual and GPU performance are
**pending**, not implied by the isolated fixture. Native screenshots
must be actual game views; this source pass does not claim photo-quality.
