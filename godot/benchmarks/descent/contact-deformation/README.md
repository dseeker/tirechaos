# Contact-local hollow carcass deformation (Jolt render hybrid)
Actual solver contact normal impulse, manifold position and mass choose two
world-aligned contact planes. Contacts are *observed* in RigidBody3D's
_integrate_forces; default integration remains active. GPU deforms the original
hollow mesh, including the inward liner. Contact-normal flattening, biased
shoulder bulge, protected bead lips, two damped independent patches, rebound
overshoot and local advection after unloading. Relative compression 0–34% and
elastic recovery up to 6.5% stretch; 50% exaggerated extreme is not yet attempted.
The normal is differentiated on the deformed surface for correct highlights.
Sampled support-plane registration reduces apparent floating while the rigid
collision hull keeps its original size. The contact patch poses and registration
are stored per replay sample. Persistent physical ground rut collider
deformation remains outstanding; 2 m terrain collision triangles cannot
truthfully represent a ~0.18 m rolling tread rut without a finer local mesh.
Existing physics-driven visual ground tracks remain unchanged.
This is the original brief's performant vertex-animation option, **not**
a true compliant/finite-element collision body.

## QA (Godot 4.8, Jolt, fixed 120 Hz)
54/54 focused assertions: ten tire meshes each retain a finite open bore,
nondegenerate indexed triangles, positive crown-liner separation, unchanged
opposite face locally and asymmetric shoulder bulge at maximum squash. Fixture
actual contacts and actual descent launch, not direct deformation injection:
- Settled 3.71% strain (5.29% initial peak), normal load alignment down; rolling
  patch remains on ground contact plane while tire-local tread rotates.
- Real 12 m/s staged drop, peak 288.07 N·s normal impulse, 31.70% compression.
  Support registration error 0.0035 m on the 0.4 m radius fixture.
- Controlled free flight: 6.5% recovery overshoot, then both patch strains and
  registration return near zero; no permanent airborne ground squish.
- Real oblique sidewall hit: 25.10% aligned with wall, finite body; corner hit
  preserves two different patches simultaneously; game records/restores poses.
- All twelve inherited suites pass: campaign 60 (all six stages, earned garage),
  garage 23, carcass 58, controls 19, extreme 13, open world 16, living world 29,
  playtest 78, route sweep 8, transitions 10, persistence 7, lab smoke 29.
  Together with focused suite: 404 assertions. All saved traces validate.
  Native Vulkan Forward+ software-rendered fixture visually inspected at 1280×720:
  real static support 3.7% vs real hard landing 31.7%, 288 N·s. Photometric
  exposure calibrated, rubber and bore visibly distinct; two genuine default
  Jolt bodies frozen at their measured contact frames. It is an isolated
  physics test fixture, not level imagery or GPU benchmark.
