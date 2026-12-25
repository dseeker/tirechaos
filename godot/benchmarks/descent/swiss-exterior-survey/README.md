# Optional original national exterior ground and zero-offset real town
Invocation: `--swiss-exterior-dtm`. Baseline unchanged, previous optional
coarse-ring skyline remains `--swiss-surveyed-skyline`.
All work strictly outside actual playable Swiss map: outer patch starts
320m beyond its southern boundary; all accepted source buildings >752m
outside map. No new collision/scoring/target nodes, paths or ponds altered.

## Original licensed ground source and actual exact altitude
Federal Office of Topography swisstopo [SwissALTI3D product](https://www.swisstopo.admin.ch/en/height-model-swissalti3d),
[OGD terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices),
© swisstopo. All30 original 2023 2m COG tiles, exact STAC SHA256 checksums,
34,530,524 original source bytes. Complete source manifest in
`assets/elevation/swiss/exterior/davos_exterior_10m.json`; reproducible
download and actual bilinear sample at projected 10m post coordinates via
`godot/tools/fetch_swiss_exterior_dtm.py` (system GDAL Python).
Same vintage, LV95/EPSG2056 and LN02/EPSG5728 as the source geographic map;
no invented altitude or datum transformation. Actual529×401 10m posts,
original elevation1490.990–2650.802m. Compact 848,544 bytes SHA256
c4c3ba8a91bc2bb67a8e8e2777ef8183ba871e87b7ca2406d69be714c5a075d2.

## Exterior mesh and edge acceptance
Actual geographic patch x[-3840,1440], z[5280,9280]; 212,129 vertices,
422,400 actual triangles. Interior156,705 posts preserve exact source altitude
including float32 bit value. Only peripheral320m/55,424 posts are blended
to legacy *displayed triangle* height at 160m ring edge. This apron is
an explicit visual transition between two real sources, not claimed as
unchanged surveyed core. Maximum source-to-apron display difference64.14m
at some steep outer points reflects the old coarse ring discrepancy.
All accepted buildings are fully within the exact unblended core.
Only825 coarse cells replaced;116 adjacent original coarse triangles
subdivided along their original plane edges, no change to physical or inner ring.
Actual1,856/1,856 patch perimeter posts and1,972/1,972 exact subdivided ring
shared posts matched; maximum height seam0.000061m, 1,104/1,104 actual
submitted triangle interpolation probes matched. Actual Jolt ray contact
on the original playable release surface unchanged. No exterior collider.

## Why source floors must remain underground
The first exact no-offset diagnostic rejected all buildings when interpreting
source FLOOR as visible surface. This interpretation was wrong: swisstopo's
[official 2.0 product methodology p7](https://www.swisstopo.admin.ch/dam/de/sd-web/znghVfuPeEHv/swissBUILDINGS3D20-ProdInfo-DE.pdf#page=7)
and [official 3.0 presentation p22](https://www.swisstopo.admin.ch/dam/de/sd-web/soHQCQXhr5Kb/Kolloquium_swissBUILDINGS3D_20250425.pdf#page=22)
explicitly locate building base at 3m below lowest local terrain, so original
roof and wall solids naturally seat through ground. Original2022 GDB tile
verified from exact public checksum90a0f8f7...; source GELAENDEPUNKT field is
unpopulated for all629 original Floor features (older region vintage).
Actual source min foundation depth distribution median2.554m, original
minimum roof clearance median2.405m. Therefore accept source building only
when original lowest foundation embed is 3m±1m, every original roof point
clears actual survey terrain ≥0.25m, all vertices inside exact survey core.
No artificial altitude shift, raised slab, added floor, or recreated geometry.
Actual 501/621 original matching building records passed; rejected70
foundation and50 roof inconsistencies. Source wall/roof original coordinates
all preserved, zero offset. Actual54,642 emitted nondegenerate source
triangles,12 material batches.9,028 accepted original floor points,
49,092 roof points; min foundation embed2.005m, deepest13.763m (sloped
ground), min original roof clearance0.260m. Previous coarse optional mode
only had162 conservative seats and applied up to7.98m visual correction;
real exterior national patch is more accurate and should supersede when
selected. Original root old optional unchanged by default.

Exact actual headless full exterior QA12/12; one-time measured patch
464ms and original source skyline585ms on shared cloud CPU, not hardware
GPU/frame-performance proof. Previous original skyline regression6/6
unchanged. Native A/B and actual full-route regression evidence separately.

## Actual native same-pose skyline and terrain proof
Native actual 800x450 Godot Compatibility software llvmpipe 3+3 frames,
same scene/camera positions, source-derived fixed target
(177.3714,578.3878,6800.478), Talwiese eye(2096,567.8099,4496) FOV55°
normal gameplay and FOV27° detail, Bergwinkel eye(3920,691.1643,1080)
FOV25°. Before: previous 160m coarse geography and 162 corrected
buildings. After: exact national10m exterior core +501 zero-offset
original buildings in genuine geographic positions, source terrain
relief visible and a denser town cluster on slope. Actual one-time
native patch442.33ms and source skyline546.488ms; no GPU/frame-rate
performance claim. No shader errors; project lighting audit settings
restored after capture. Pixel extent >12/255:2.022% normal FOV,
5.570% Talwiese detail,1.151% distant Bergwinkel. This measures actual
visible change, not aesthetic quality. Foreground terrain and nearby
schematic architecture remain identical; older base's sky still clips
facing the sun. No photoreal claim.
In addition to actual rendered evidence, precise terrain LOS sampling
every20m from unchanged camera eye positions: Talwiese actual original
roof-top samples98 old coarse vs239 national, Bergwinkel129 vs202.
Final actual exterior geometry/visibility QA14/14.

Full original fixed120 natural radial career QA with
`--swiss-exterior-dtm` and low-quality flag, independently11/11:
the original unassisted SUV bearings travelled exactly966.003m and
2626.511m, same endpoints, drops, hits, scores and camera samples as
prior full regression. The exterior scene is visual-only (headless
game does not instantiate scenic render meshes); separate actual
12+2 exterior tests directly verify no collider added and unchanged
original Jolt ray. Previous legacy skyline geometry/visibility6/6.
