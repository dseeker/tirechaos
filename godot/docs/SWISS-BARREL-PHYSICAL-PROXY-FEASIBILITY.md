# Swiss authentic barrel physical proxy feasibility — HELD / test only

Stacked on visual source-dent review
`2a589b2b570b1053f52f3a8637061f21c87c9c9f`. No production scripts, feature
flags, default changes or runtime shape replacement. The test-only builder
and QA are not imported by any game scene. Physical source-shell
approximation is feasible in this controlled case, but **not ready to enable**.

## Established approach
Godot dynamic RigidBody3D uses convex shapes; a global convex hull fills
localized concavity. Prior compact steel-drum review uses overlapping
axial convex bands but starts from a generic cylinder. Here partition the
actual 156-point/308-face exact convex topology of the existing CC0 source
mesh (see authentic barrel source review), not a new cylindrical shell.
Use eight overlapping axial slabs within the exact original hull.
Sutherland–Hodgman clipping partitions source faces and constructs cap
polygons; each actual visual dent direction clips only when that slab's
physical inward reduction is >=3mm. Each plane is at 75% of the actual
deformed visible triangle support reduction, retaining conservative backing.
No transverse hole through the body, radial expansion, or source geometry
replacement before first real impact. All computed points are inside
original source hull; source top/bottom protected.

Cache exact source slab faces and immutable source vertex/edge interpolation
witnesses. Deformation preserves source vertex y and indexed topology, so
the exact support of a triangle clipped to y planes is given by retained
vertices/edge intersections. Validate source y/order assumptions; direct
independent triangle clipping verifies cached support for both actual
revisions. Warm build uses only data; future workers must receive immutable
numeric data, no live Node/Mesh/PhysicsServer access.

References: [Godot ConvexPolygonShape3D](https://docs.godotengine.org/en/stable/classes/class_convexpolygonshape3d.html),
[PhysicsDirectBodyState3D](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectbodystate3d.html),
[RigidBody3D](https://docs.godotengine.org/en/4.8/classes/class_rigidbody3d.html).
Godot built-in Jolt public inertia setter accepts a diagonal, not an
arbitrary full rotated tensor. Authentic source full auto inertia is almost
diagonal, but **not exact**. Never silently change that initial state.
The QA-only experiment after an actual solved hit captures actual original
local full inertia, computes the measured diagonal approximation and
rejects unless relative tensor, angular momentum and energy errors at
current spin are all <0.02%. Deferred swap adds new shapes/removes old with
same measured mass/COM/pose/linear/angular velocity and no artificial
torque, force, teleport or impulse correction. Recheck actual immediate
and following-state tensor/energy/momentum; second revision retains the
same original reference. Failure holds visual-only. This is a conservative
rigid-contact approximation, not softbody/FEM, steel stress calculation,
or exact tensor/energy conservation.

## Reproduction — compact actual Jolt only
```sh
godot --headless --path . --script res://tests/swiss_barrel_physical_proxy_qa.gd -- --swiss-authentic-barrel-review --swiss-authentic-barrel-dents-review
godot --headless --path . --script res://tests/swiss_barrel_physical_proxy_qa.gd -- --swiss-authentic-barrel-review --swiss-authentic-barrel-dents-review --feasibility-no-replace
```
The second flag is **QA only**, not a game feature flag.
Physical feasibility29/29, no-replacement26/26, no errors/warnings.
Actual production source barrel/mesh/hull and actual stage ledger. Fixture
places finite source body in compact gravity-free Jolt space, launches
mini-car tire with normal initial rigid motion, no later transform or
velocity edits to barrel. Both first/source and fixed-frame control
records identical to prior visual-only source candidate. First contact
JSON SHA256 (Python json.dumps(sort_keys=True)):
`f07a0703b0e6c4c87bc0546a7a8d2248a4eb693452828992f2e6ea533d497c94`.
First actual impulse45.793533Ns, body peak3.721761m/s, 440pt once.

### Actual geometry and rays
After actual first visual dent, 6 of8 bands change; 840 total convex
points. Independent direct clipped support and cached witness support
agree exactly (0m). Minimum visual backing3.381mm across all clipped
planes; two-sided axial overlap8.742mm, all raw new points and deformed
visible points inside original hull within0.015µm.

Actual Jolt radial source dent ray (physical local space):
- original convex shape0.233317047m;
- segmented physical shape0.208942428m, actual inward change24.374619mm;
- global convex hull of same segmented points0.231020853m, refills22.078425mm
  of local concavity;
- actual rendered-source triangle radial0.200500086m, candidate retains
  8.442342mm backing rather than clipping inside visible shell.

336 actual seam rays and32 protected end/rim rays: zero missing support
rays, max outward numerical Jolt difference0.861mm, rim max difference
0.000358mm. All source resource points inside original hull.

### Deferred live replacement and subsequent actual collisions
Original measured local inertia kg·m² approximately:
`[[.715909,-.000046,.000006],[-.000046,.370429,.000042],[.000006,.000042,.716444]]`.
After initial actual solved contact both arms wait fixed swap frame86 and
second release frame94. Immediate body pose/velocity/spin/mass unchanged.
Actual following inertia error0.008197%, angular momentum0.016801%,
rotational energy0.000179%, all below strict0.02% (not exact preservation
of the full tensor). Pre-second position, velocity, spin and actual
incoming tire motion identical between physical and no-replacement arms.

| Subsequent actual contact | physical eight-slab | original convex control |
|---|---:|---:|
| body-local radial measured contact | .193796m | .215457m |
| normal impulse Ns | 49.973618 | 39.194420 |
| peak finite body m/s | 6.513940 | 6.456480 |
| source score / count | 440 / 1 | 440 / 1 |

Real subsequent physical contact 21.662mm inward, different solved
response as expected, not an artificial velocity impulse. Actual repeated
hit yields two distinct visible source patches, second real geometry
revision maximum clip30.823mm, independent triangle support exact, min
visual backing4.058mm, overlap8.742mm. Second deferred replacement
preserves same body motion, actual original tensor error0.008189%,
angular momentum0.016769%, angular energy0.000431%, below bound.

Then fixture enables actual gravity after repeated impacts and adds
ground, no body pose/velocity writes. Over300 actual physics frames:
physical158 ground-contact ticks, min support -11.48mm, finite, final
center .23240m above floor, speed .415m/s (still rolling, not a rest
claim). Control140 ticks, min support -19.41mm, final center .23200m,
speed .0445m/s. Both remain supported, no tunnel. This is not a full
streamed public mountain stress test.

## Measured CPU budget — why held
Warm single-patch geometry typically2.4–2.8ms in short measurements;
cold source slab and witness cache~14–17ms on this cloud CPU. Actual
two-patch revision measured4.25–5.92ms, actual deferred eight-shape
install~2.05–2.41ms. Actual serialized warm geometry replay of same real
source impact data (not 8/32 live bodies or GPU profiling):
- 8 one-patch builds35.420ms; 32 builds134.137ms.
- 8 two-patch builds40.913ms; 32 builds153.959ms.
- All80 builds produced valid geometry. With ~2.1ms install each,
  total CPU work estimated52–58ms for8 and201–221ms for32, not a frame
  budget. At120Hz one physics tick is8.33ms.

Do not run synchronous geometry or bulk engine shape installs. Future
bounded queue must coalesce newest revision per resident barrel, use
pure immutable numeric worker inputs/outputs only, restrict one worker
and measured main-thread install budget, reject stale/nonresident/freezing
bodies, require a safe separated/contact-free interval and recheck actual
inertia/momentum/energy bound before/after install. Park/retire/score
behavior immutable. If any gate, CPU budget, numerical, support, or
conservation check fails, keep prior conservative physics and visual
dent only. Actual GPU/Web, full terrain streamed contacts, natural
repeated impact stress, terrain support and platform profiling remain
required. Do not claim full softbody or enable the physical proxy.
