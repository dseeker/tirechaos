# Irish turf and Compatibility shadow refinement (v0.3 candidate)

Isolated art-only pass from exact published f922b6d406e3c5f47a68d00602c7d6508d624070.
No physical height, triangle geometry, route, target/collision body, score,
farm structure, HUD, progression, or geographic Everest changes.

## Findings and changes

Actual same-camera 1280x720 Godot 4.8 Compatibility/llvmpipe frames exposed
the most prominent repeated contour/moire patterns as self-shadow artifacts.
A diagnostic turning off all sun shadows removed most of those lines; simply
doubling shadow bias reduced but did not solve them. We deliberately did not
disable the sun or all shadows. For shallow Ireland in Compatibility only,
disable self-casting of the primary terrain mesh while retaining its normal
shadow reception. All actual objects and tire still cast shadows; steeper
regions and native Forward+ retain their original terrain self-shadowing.
A scanned boulder control shows a distinct attached ground shadow with the
terrain caster off, and its shadow disappears only if its own caster is
disabled. This is a bounded low-cost solution for the lightweight renderer,
not the final photometric shadow solution for large steep worlds.

The full/native and browser terrain shaders share world-space landcover,
soil exposure and arithmetic noise, two independently rotated texture domains,
mip gradient/distance blending, physically separated normal and color fading,
and the same color treatment at the near-terrain/backdrop seam. Existing
CC0 scans and actual native 12 / Web 5 bound texture samplers remain. The
non-photometric Compatibility palette has moderate desaturation and calibrated
brightness, no previous magenta correction or first-pass neon green.
Native avoids heavy coarse relief at distance while preserving its PBR
roughness, normals and AO near the tire. Compatibility-only Irish atmosphere
reduces direct sun fog overscatter and slightly reduces density; real sky
panorama and native photometric light configuration unchanged.

Real vegetation source meshes remain at supplier scale. Meadow edge coverage
tapers over 8m, soil and slope weighting aligns with visual ground depletion.
Web spacing 2.5m -> 2.15m and slightly more taller-clump variants; source
foliage LOD, no-shadow-caster status and collision-free implementation retained.
Existing fixture reports Web 1,907 instances/107,211 source triangles (previous
1,644/85,448); native 92,272/7,579,919. Both existing budget tests pass,
including 15 authentic materials and profile-specific smooth LOD. Existing
outdoor QA confirms 51 actual targets, three hazards, 45 trees, no changes
to boundaries, existing photometric sun, scene fog and real source texture
bindings.

## Repeatable evidence

Before source from exact immutable base:
    git show f922b6d:godot/shaders/irish_turf.gdshader >/tmp/irish-turf-before.gdshader
    git show f922b6d:godot/shaders/irish_turf_web.gdshader >/tmp/irish-turf-web-before.gdshader
    godot --headless --path godot --editor --import --quit
    godot --headless --path godot --fixed-fps 120 -s res://benchmarks/descent/irish-turf-v03/compare.gd
    godot --headless --path godot --fixed-fps 120 -s res://benchmarks/descent/irish-turf-v03/compare.gd -- --web-budget
    godot --headless --path godot --fixed-fps 120 -s res://tests/irish_surface_fixture.gd
    godot --headless --path godot --fixed-fps 120 -s res://tests/irish_surface_fixture.gd -- --web-budget
    godot --headless --path godot --fixed-fps 120 -s res://tests/descent_outdoor_art.gd

Render actual same-scene shader and lighting A/B in **isolated** Compatibility
test checkout with physical light units disabled (as they are for actual Web;
do not change native/project release settings):
    cp godot/project.godot /tmp/irish-turf-original-project.godot
    ( trap 'cp /tmp/irish-turf-original-project.godot godot/project.godot' EXIT
      sed -i 's|lights_and_shadows/use_physical_light_units=true|lights_and_shadows/use_physical_light_units=false|' godot/project.godot
      godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 120 --path godot --script res://benchmarks/descent/irish-turf-v03/compare.gd -- --out=/tmp/irish-turf-v03-final --with-prop )
For separate projection diagnostics use --shadow-probe. One fixed real production
ground mesh, four production backdrops, same camera transform/light, the same
refined vegetation fixture for both frames (to isolate material/shadow),
and optional actual scanned boulder geometry. No screenshot paint-over or
synthetic gameplay. All physics ray probes exactly identical (0.0m delta).

Native software GL final A/B passed 12/12 checks. Source vegetation budgets
passed 6/6 in each mode. Native/desktop full shader resource path confirmed 8/8
headless, existing outdoor native scene QA 36/36. No GPU or browser framerate
claim. Software Compatibility wide scene draw calls 8 ->7 and submitted
primitives 156,632 ->113,432; close with identical vegetation 26 ->25 draw
calls and 160,782 ->117,582 submitted primitives. This is actual rendering
counter reduction, not a measured real hardware speedup. The scanned boulder
still casts a real shadow; visual striping reduced. Bare landscape remains a
material fixture, not photorealistic AAA final art; native Forward+ physical
GPU review, terrain microgeometry, realistic props and dense scene composition
remain production acceptance steps. Never claim these proof images are full
gameplay captures or native GPU screenshots.

## Final follow-up: actual native Forward+ software render

The full 12-sampler material initially compiled and rendered in desktop
software GL, but forced non-photometric GL is not valid native art acceptance.
Its visible material branch artifacts motivated a small robust shader fix:
explicit texture derivatives are computed before varying branch selection,
and all tangent normals reconstruct a positive hemisphere from the stored RG
channels rather than assume blue survives texture compression. Same sampler
counts, no new textures. Final exact material revalidated in 1280x720
Compatibility (12/12) and lightweight headless (8/8).

Matching Mesa software Vulkan driver isolated in /tmp, no installed project
dependency, initialized actual Godot 4.8 Vulkan 1.4.305 Forward+ with
llvmpipe. Run the same A/B fixture with native photometric light configuration
and 720x405 reduced render size, --small-forward disables AA and captures
wide material-only views. The bounded run produced two real frames and
passed 10/10 assertions, including unchanged native terrain self-caster,
12 actual bound source texture resources, active sun, and zero differences
across the 100 actual Jolt terrain ray samples. Same render counts:
9 draw calls and 297,040 submitted primitives for both frames; texture
memory 198,016,896 bytes. Actual original black PBR speckle patches and
yellow-brown palette noticeably reduced; revised grass reads more coherent
green. In fixed raw native screenshot crop x80..649/y250..404, pixels with
luma <70/255 dropped from 2,622 to zero; local high-pass luma RMS fell
10.225 to 1.343. This verifies visible issue correction, not a photoreal
quality score. Native renderer software evidence is not desktop hardware
performance or full game capture.

Compatibility shadow-specific control (unchanged material, fixed camera)
in crop x80..459/y440..629 high-pass luma RMS reduced from 3.328 to 2.044
when only the terrain caster is disabled. A fixed prop-shadow crop
x525..577/y526..575 with the terrain caster off showed 1,063 pixels
darkened by at least 10 luma levels with the authentic scanned boulder's
caster active versus explicitly disabled. No global lighting disabled
in the production candidate. Existing ground remains an actual shadow receiver.

Final Web export pack generation succeeded with all three material shader
resources included (full, web, common include), actual project settings
restored and no template/browser execution claim. Native real GPU and
actual WebGL browser performance acceptance remain outstanding.
