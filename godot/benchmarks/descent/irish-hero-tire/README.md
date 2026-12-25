# Irish Meadows hero tire asset polish

The single player tire is now an original high-detail indexed hollow shell
(74,240 vertices / 148,480 triangles), preserving the rigid Jolt collider and
contact-local deformation. The dense tread geometry uses the integrated
reprojected normal relief from an actual CC0 tire scan (5.32 mm recess on the
Standard; Slick nearly zero; Monster/Tractor use their own deeper molded lugs).
Geometry normals include actual relief; contact-local squashing recomputes
deformed normals. The source scan contributes 2K photographed color, tangent
normal, AO and roughness, continuously reprojected to ring coordinates with
padded atlas tiles/mipmaps. Source weathering and actual sidewall markings plus
original raised rubber lettering. Standard remains dark unpainted dielectric
rubber; no stylized orange/blue lines on its material. Source/license hashes and
offline rebake scripts recorded in assets/ASSET-SOURCES.md. Low-poly Avalanche
geometry is unchanged. No download is needed at runtime.

A bounded 64-sector material-local soil/wet/snow mask accumulates only during
an active solver manifold against the actual terrain. Angle is the contact
position on the rolling rubber, not a world-space painted band. Dirt is
retained through free flight, dampness dries, loose snow sheds at speed. The
texture is uploaded at 15 Hz, recorded in replay as 256 bytes per pose.

38/38 hero assertions pass: all 10 high-density shells watertight and
nondegenerate at maximum squash; inward normals and open bore; measurable
grooves or smooth slick; actual Ireland launch 179 terrain contacts with
8.03% peak soil, transfer ceases airborne. Real replay includes contact
material. Inherited deformation 54, garage 23, controls 19, carcass 58, campaign content
45 and full six-stage campaign 60 passed on this isolated branch. 297 combined
assertions; saved traces validate. Initial 1280×720 software Vulkan fixture
with concurrent runs was killed (137). Subsequent isolated compact Vulkan
Forward+ fixture at 960×540, 2 llvmpipe threads, MSAA/SSAO off for capture
only, rendered and was visually inspected: photographed rubber, tread grooves,
hollow bore and actual settled floor contact visible. This is a material
inspection fixture, not an Irish level screenshot or hardware FPS benchmark.
No physical terrain rut collider edits in this workstream.
