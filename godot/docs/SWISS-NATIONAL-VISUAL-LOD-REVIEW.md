# Optional camera-budgeted Swiss national visual source LOD

The existing genuine 2m national collision source only streams a bounded 3×3
160m microtile ring (+ predictive tile) around the subject. The remaining
resident 10m physical patches and distant 40m broad meshes had far less visible
geometric detail even where the full 2m source exists. This experimental native
flag `--swiss-national-visual-lod` (requires explicit `--swiss-survey-detail-full`)
adds an independent render mesh manager. It reads the already checksum-verified
local 2m source residual archives without changing source physics caches, Jolt
bodies, collision materials, world height/normal queries, targets or scoring.

Only inactive fine patch MeshInstance3D resources and nonresident coarse chunk
MeshInstance3D resources can be replaced. Near visual sampling is 2m or 4m
actual source posts; medium broad sampling is 8m actual source posts. Existing
10m perimeter geometry remains exact via fans retaining every old edge post;
the same 8m microtile feather and pond mask remain, matching eventual physical
source activation. Camera projected footprint and actual source residual
quantiles rank candidates, not an authored preferred route. Independent near and
medium budgets total 200,000 triangles, up to 32 meshes, six source chunks in
cache, two new meshes per ordinary update; original visual resources are
restored when they leave desired view. Active physical detail remains rendered
from its existing collision-identical mesh. No artificial roughness or extra
runtime downloads. The flag is not a default and is disabled on Web.

The matched review keeps full national source, one-stop physical exposure and
40m exterior source equally enabled in both arms. Seven actual Forward+ CPU
Vulkan poses use the previous verified camera/lighting fixture and actual
source-geometry/mesh/physical witness. Renderer evidence is not actual GPU
frame-rate or AAA artistic acceptance. A modest visual gain does not justify
blindly enabling this flag by default. Existing native package source remains
unchanged until an explicit later integration decision.
