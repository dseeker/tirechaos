# Surface particle quality — actual contact review, optional

**Status:** implementation candidate; evidence gates below must pass. Not a
claim of final art, measured physical soil deformation or hardware FPS.
All changes are isolated on qa/shared-surface-particle-review based on
staged native QA commit 469d931805f9904c309ef8926b2c800cd1c80fb3.
Enable --surface-fx-textured to compare; Web/compatibility uses a simpler
CPU trajectory / texture billboard material, without depth or screen copy.

## What was deficient and what is in this candidate

| Surface / source event | Existing issue | Candidate / physical limits |
|---|---|---|
| Grass and dry dirt / compact gravel | Large soft circles, no separate fine grains or living grass-like shreds | Positive existing terrain Jolt contact only; actual tire radius/width/mass, slip/load/velocity scale fine source grass strips and mm-to-cm soil grains. Existing rolling manifold-hold event path stays intact; no new sprite birth on hold alone. |
| Wet dirt / mud | No legitimate material split | Moist tire after the existing actual water penetration event, then positive ground contact. Dark ragged wet-source soil flecks only; no new traction or mud score. Explicit future MUD game role supported; no invented terrain moisture survey. |
| Snow and ice | Broad round white cloud and opaque five-sided grains | Existing actual snow solver, powder/rut counters and collision are untouched. Fine texture powder (35–160 mm initial maximum; expands softly) and 3–22 mm grains; bounded visible count. Legacy descent snow uses its own positive source ground verifier. |
| Water entry / skip | 2–9 cm low-poly water spheres, broad mist | Existing fluid force/entry/exit/skip/score and deterministic ballistic source records remain exact. Fine 4–20 mm texture droplets, velocity-aligned streaks, softer 65–300 mm mist, same existing ripple history. |
| Lava / hot rubber | Bright opaque molten glob geometry, overlarge smoke | Existing heat, drag, char, warning and real source vent queries unchanged. New visual molten splatter only from positive existing source lava ground contacts; authored fine warm 8–32 mm sprites, restrained rising smoke. Ambient verified SDF/lava vent art is not counted as tire impact. |
| Object impacts and rubber | Prior decorative box chips could resemble blocks | Existing Irish accepted true irregular tiny ArrayMesh chip scale is retained, independently accepted combined Montanaia gust/ring/streak retained. These decorative chips remain distinct from true solver physical target fragments. No force or score change. |
| True Swiss source local road | Source-specific actual dust/track/leaf press owner already exists | New generic geographic observer skips existing verified local source role to avoid two plumes. Broader verified ROAD_NATURAL maps to loose gravel visual only; ROAD_HARD does not become loose dust merely due a road label. |

## Texture and renderer policy

* Reproducible tools/author_surface_particle_atlas.py and exact source
  SHA-256 manifest assets/surface_fx/SOURCES.json. True existing Poly Haven
  CC0 grass leaf silhouettes, ground and snow scan color crops; original
  authored dust/powder/mist/smoke/fluid sprite masks and four-frame atlas.
  No third-party flipbook or synthetic image presented as source photography.
* GPU-instanced atlas quads, CPU deterministic real contact source trajectories
  where existing physics or replay needs them. Native per-fragment soft
  reverse-Z proximity fade, velocity-aligned cards, camera near fade, FOV /
  distance and subpixel footprint cull. Compatibility avoids depth/screen
  copy. Native Vulkan/GL rendering must be tested, not inferred from parser.
* Existing accepted physical target fragments, actual impact events, ice
  fitting, snow avalanche chunk mechanics, trajectory and scoring unchanged.
  Accepted Irish irregular chips and independently verified combined narrow
  impact gust/ring/streak are retained from source, not replaced with atlas.
* Native visual pool caps and lower Web budget; actual emitted and visible
  count plus projected transparent pixel-area proxy. The proxy describes
  possible overdraw, not measured GPU performance.

## Gate checklist (no false completion)

- [ ] Verify all exact input source texture bytes and generated atlas SHA.
- [ ] Actual independently initialized ordinary legal Free Explore grass, dirt,
  snow, water, lava routes, full physical/score/contact event A/B.
- [ ] Actual wet tire leaves water and physically touches eligible dry ground:
  verify wet fleck births only with positive ground contact. If no such route,
  report wet mud not yet proven instead of simulating a hit.
- [ ] Actual native low ground camera 720p source A/B per stage, exact physical
  pose and camera, human review of shapes, colors, alpha, believable scale,
  no clipping or bright giant polygons; no fabricated events.
- [ ] Compatibility renderer actual source fallback smoke. Browser export
  with opt-in needs subsequent explicit Web test; no hardware FPS claim.
- [ ] After Skate Cam implementation lands, run its real production camera
  across same legal routes plus high speed and airborne/landing cases.
- [ ] Evaluate GPU-side process/atlas animation for very high concurrent
  loads only after current deterministic event and Web fallbacks verified.
- [ ] Add actual archive metadata, screenshot critique, performance counts
  to source roadmap; no merge or promotion until parent reviews.

Official Godot guidance:
[Particle process material properties](https://docs.godotengine.org/en/latest/tutorials/3d/particles/process_material_properties.html)
describes velocity alignment and lifecycle/animation inputs;
[BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html)
documents the soft proximity fade and atlas animation properties. Native
custom atlas implementation applies the equivalent soft depth and per-frame
billboard policy explicitly for the shared CPU replay/contact pools.
