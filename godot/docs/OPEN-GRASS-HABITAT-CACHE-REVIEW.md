# Exact visual habitat-grid reuse — isolated source-only review

Parent `d31e9a22515ccc2c84abb1e80e9e60d8e916ebf1`, existing reviewed
exact corner cache. No registry/default, geometry/LOD/reserve caps, actual
physics, contact habitat/atlas/width/recovery, shader, data acquisition or
workflow modifications. Optional `--open-grass-habitat-cache`; explicit
`--no-open-grass-habitat-cache`, explicit parent tread negative or legacy
stream disables this new option. Renderer-independent CPU option, not a
claim that either renderer is now realtime. Existing older parent negative
handling is separate.

The immutable actual source visual habitat grid samples every 2m. Original
4m close/16m core/detail cells overlap this exact lattice; each repeated
`_site` calls the actual terrain collision height, actual profile normal
(four exact source height evaluations), and actual mapped/authored landcover
weights. This candidate reuses the exact returned Color keyed by the exact
Vector2, with no quantization, no interpolation change, no altered RNG,
density, exclusion or accepted root record ordering. Cache lives only in
one configured grass instance and is bounded to 4,096 samples, with clear on
capacity and new configure. Known actual immutable authored Highland/Irish
or loaded mapped Irish source and exact landcover owner only; unknown
landcover or changed owner/world-profile fails closed. Actual contact
habitat calls the original `_site` directly; no solver mutation. The
default/negative record path directly calls the original source method.

## Cheap actual source test (not full scene)

`godot --headless --path godot --script res://tests/open_grass_habitat_reuse_microbench.gd`.
Actual configured source owners, actual source cell parameters and prior
observed launch anchors. Chosen test neighborhood is not a recorded loaded
scene residency trace. Actual source samples, same 9,027 points and bytes:

| Source | Exact source evaluations | Reuse hits | Median direct | Median reuse |
|---|---:|---:|---:|---:|
| Authored Highland | 3,249 | 5,778 | 277.308ms | 107.268ms |
| Named Irish GLO30 DSM/2m mapped source | 3,249 | 5,778 | 76.252ms | 25.355ms |

Exact byte SHA authored `e0239ffb67bcfab41e5ce472c8d6948bc354780fca347fa3ff90051428fd82c4`,
named mapped `b50da19ba65f2ca54f0e512486b03ab125e21fe80cc007ff2cb7b3b6474321de`.
Actual original and reuse `records` arrays equal (role, p, pose, color,
rank and order) in each of the three strata at both native and low-budget
density: 5,553 authored and 11,774 named accepted packet samples. Actual
forced cache-capacity clear followed by repeated original and reuse
evaluations also exact. The test deliberately constructs source owners
without loaded scene occupancy/live camera/collider/renderer; it does not
establish actual resident-root cohorts or gameplay. Godot teardown emitted
four ObjectDB instance warnings for isolated unattached source owner
construction; test exit0 and no source script errors. Native/Compatibility
here means the CPU density profiles only.

## Remaining performance and visual work

Previous actual gameplay corner-cache source record 3.567s READY and
333ms worst incremental, not realtime. This benchmark eliminates 64% of
repeated habitat samples in the selected grid, but cannot extrapolate
to end-to-end frame time. Profile live READY and moving strata separately
with this optional cache, prove strict active solver rows/atlas bytes,
accepted source packets, near no denial/add/remove, actual exclusions,
geometry reservations and native/actual Web visual parity. Also audit
cache reset cadence and effective owner negative on real game. No native
frame or hosted run in this branch.

Next source opportunity: original stable far/core and additional near
legacy flora plans generate complete legacy grass/turf rows merely to retain
roles5/6. Do not remove rejected rows before the existing RNG/density/
rank cutoff/core-subtraction decisions; preserve identical fern/heather
selection IDs, rank and geometry, and profile phase cost first. Candidate
compact record representation / exact preacceptance filters likewise must
preserve RNG draws and source math. Keep actual foliage continuity via
existing independent blade strata and near guards; do not lower density,
cap, fade distance or terrain detail to claim a performance win. The
separate photographed natural morphology and pressure-leaf preservation
candidates are visual source reviews, not included or qualified here.
