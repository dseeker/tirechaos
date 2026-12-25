# Everest snow release prototype

Experimental new-generation path. This is a stylized, controlled game simulation, not real avalanche engineering or forecasting. No default campaign change; does not award scores or alter tire integration. The fixture terrain is analytic with a cross-slope and a flat section. It is not Everest DEM, so these data do not establish DEM visual acceptance or natural playability.

## DEM integration

```gdscript
var snow := EverestSnowAvalanche.new()
add_child(snow)
snow.configure(terrain, 5000.0, true)
tire.snow_contact_sink = snow.observe_contact
snow.telemetry.connect(trace_event)  # trace_event(kind: String,data: Dictionary)
snow.cinematic_release.connect(snow_director) # (point, downhill, severity)
```

Terrain supplies world-coordinate `height(x,z)`, `normal_at(x,z)`, `outside_map(p)`, optionally `absolute_elevation(x,z)`, and physical collider bodies in **everest_snow_surface** (layer 1). Keep terrain and component's parents in world-aligned identity transforms. Real tire `TireDeformableBody` reports solver-manifold normal impulse, previous-step incoming velocity, mass and radius. Contact observations are resolved outside the integrator; repeat contacts with the same patch are merged per step. No terrain collider name assumes a particular DEM tile. Streamed terrain owner can use `flow_fronts()` to retain physical terrain ahead of the four possible moving snow fronts, in addition to the tire. Chunks outside the terrain or below the actual mapped ground are retired rather than permitted to freefall. Recreate this component per run for fresh snow.

The game classifies deterministic snow patches by source elevation and terrain normal plus a procedural coverage field. Every snow contact can form a narrow projected compression mark; high loading spawns spindrift. A sufficiently energetic real contact in an unstable, unspent patch creates up to 16 physical snow chunks. Initial contact launch momentum is capped at 20% of measured impulse and initial kinetic energy at 10% of incoming normal translational energy. Later downhill motion is Jolt gravity and physical terrain contact, not a velocity animation. The maximum is 4 simultaneous releases/64 rigid bodies plus 120 conforming translucent scar marks and 12 bounded GPU powder emitters. Rigid chunks are on a separate collision layer, so they cannot create fake target awards or impart unvalidated impulses to the player tire. Flow-front motion emits soft billboard powder, measured travel/fall, live mass, kinetic energy and gravitational work. Cinematic release signal provides point, terrain downhill direction and normalized severity; the implementing career camera decides the timing.

## Reproduce

From `godot/`:

```sh
godot --headless --path . --editor --import --quit
XDG_DATA_HOME=/tmp/everest-snow-qa godot --headless --path . --script tests/everest_snow_qa.gd --fixed-fps 120
```

22 assertions passed. Actual cylinder contacts in Jolt verify stable ground and weak child tire do not trigger, a 110 kg collision triggers once, contact energy and momentum caps, gravitational energy budget, cross-slope movement/fall, 64 active bodies at saturation, one-shot depleted patches and cleanup. 360 fixed physics steps completed in 355 ms wall time on shared CPU; this is explicitly **not GPU FPS**. Physical fixture trace is included. This is local slab-scale (maximum ~480 kg per patch), not a full multiphase powder/air continuum or a multi-kilometer avalanche. No chain propagation into adjacent terrain patches yet, no snow-to-tire drag/entrainment, no physical terrain deformation, no validated hardware GPU screenshots; visual scars are surface-conforming overlays and particle powder visual simulation. True-scale DEM integration and directional camera/audio production pass remain separate.
