# v0.4 radial Caldera prototype (independent of verified axial baseline)
Opt-in `--caldera-radial` selects an actual 4480×4480 metre authored fictional
volcanic massif, with summit start on the western rim of a real 124m-diameter
crater, three lower breached rim sectors, interior lava pool, irregular
basalt cone and eight traversable outward valley catchments. Inward
launches physically descend into the crater; an inward route may fail if
momentum cannot traverse its opposite rim. Outward or tangential routes
spread across all bearings. No rail, force or scripted transport.
Shared regional collision service uses sparse 32m far visual meshes and
exact 2m local physics; shared compass convention 0=N, 90=E, 180=S, 270=W.
Initial safe recommendation 270° outward from the western rim; aim then
supports the full 0–360° compass. Progress uses maximum actual radius from
launch, separate total path, never a left/right-only axial gate.
Three irregular feeder flows, three partial volcanic fissure arcs and
five pools have matched CPU/ground-shader masks and existing actual heat,
drag, warning and particle feedback. Heat/valley cannot freeze the tire.
Real static expedition sites and parked finite-mass cartons distribute
around all eight catchments with existing actual collision-based ledger.
The exact shared radial service API is coordinated with the Dolomite
owner. Integrate the common service/compass implementation once, not as
two competing versions.
This is a source prototype checkpoint, **not yet actual playtest or
hardware-GPU verified**. The separately committed axial Caldera branch
has independent fully verified 2215m natural run and 9-hit/3747-point
clean-career clearance. That verified axial baseline is not replaced
until radial test evidence exists.

Geometry-only proof after initial checkpoint: Godot editor import passes,
`caldera_radial_geometry_qa.gd` 28/28 actual assertions. Rim is >50m above
lava pool, all eight compass sectors have genuinely lower ground at 500m,
all eight valley destinations resolve to their correct index within the
physical bounds, seven actual Jolt raycasts match exact sampled collision
height including multiple tile seams and crater floor. Fine collision
residency stays <=10. This is geometry and physical collision evidence,
not a completed natural radial launch or verified radial career score gate.

Full-scene actual compass launch diagnostic: `caldera_radial_launch_qa.gd`
15/15 assertions. Real earned stage loaded and 0–360° slider available.
North, east, south and west each launched the real rigid tire and moved
approximately 3.4m in the selected bearing within 30 physical ticks.
Outward progress recorded correctly irrespective of X direction. These
short diagnostics use normal level restart; no claim they completed a
natural full run. Run with `--natural-radial --bearing=270` for the
separate actual uninterrupted west-route trial.

## Actual uninterrupted westward radial run
On launch-verified source 2806509, real clean-career earned luxury car,
compass 270° from actual western crater rim, no mid-run repositioning,
settled after 188.34s with 2181.76m total path, 1880.21m max radial
progress, ~782m physical drop, peak18.34m/s (~66km/h), actual lava contact
peak0.55s, west valley milestone, supported sleeping rest 2.0083s,
0.0307m drift and zero linear/rim speed. 53 local collision tile builds,
peak9 fine resident, 784 coarse tiles at 32m. Actual score896 and zero
distinct hits correctly did **not** qualify the unchanged radial career
gate. The existing general descent trace validator passed sequence,
finite-state, uniqueness and score conservation. The stricter career
hit/clear validator requires positive hits/clear, so it is intentionally
not a pass on this zero-hit natural route. The separate axial predecessor
qualified the original gate; radial target balance still needs its own
clearance run before release acceptance.

## Metre-scale volcanic detail preview
Use both `--caldera-radial --caldera-dense` to test the opt-in common
streamed metre geometry. The default 2m radial collision remains unchanged.
The shared density service has the 160m tile grid, physical congruent
HeightMapShape3D, bounded near collision residency, seam skirts for visuals,
prefetched arrays and camera-informed medium visual meshes. Volcanic
weathering contributes up to 23cm relief, avoiding the launch crown,
crater interior, hot flows and lower basin (visual material never changes
actual lava SDF). Actual regression measured 13.23cm maximum change at
sampled sites, changed 36/41 samples.

Dense geometry QA 42/42, baseline 34/34, including fractional and seam
actual Jolt rays and resident HeightMapShape3D verification. Peak four
1m tiles / 204800 triangles during stress teleports. Peak CPU sample
1068.9ms on stressed cloud; rapid discontinuous teleports are not natural
prefetch workload but this demonstrates the high cost of complex volcanic
height computation, not production GPU or CPU acceptance. Actual four
compass release diagnostic 15/15 with 3.4m moves and correct direction.
Previous axial and 2m radial natural route proofs are not a dense
full-career gate proof. Existing Caldera VFX regression17/17 passes.

Both mountain material profiles use actual scanned basalt, neutral dark
ash-toned macro variation, irregular variable hot crack networks,
discontinuous lava pools, slow radial downslope advection and less
overbright persistent emission on crust. Actual dense native Compatibility
fixture saved three real matched images; same physical inward launch
touched lava at98.675m path, drop73.409m, heat.15s. This is native software
OpenGL evidence, not photoreal or hardware GPU acceptance. No shader compile
errors; two existing GL texture warnings on shutdown.

## Matched crater surface correction
A native software Compatibility caster-off A/B logged four noncasting local
tiles, but the distant crater PNG was byte-identical to the caster-on
baseline. Thus the suspected shadow acne was not causal; the shadow change
was rejected and normal shadow casting is preserved for both GPU profiles.
The final radial-only Compatibility material uses true world triplanar
cliff projection (rather than a single XY map on walls facing arbitrary
bearings), normal-basis conversion and distance-faded normal detail in
both profiles. Actual identical-camera native captures show softer, less
contrasty contour repetition, but the distant scanned texture still shows
periodic bands; further photogrammetry/macro material work and hardware
Forward+ review remain. Final verified caster count4/4; real inward
physics path98.675m and heat.15s unchanged. No shader compile errors.

## Audited volcanic PBR scale and material variety
Radial Caldera now uses three explicitly source-verified natural CC0 rock
materials: Poly Haven Dark Rock (measured 2.421m width, 2048² color,
GL normal, roughness and AO), Rock Ground (1.5m scan, existing 2K maps)
and angular Rocks Ground01 (2m scan, existing 1K maps). These are
photogrammetric natural rock, not literally measured named volcano basalt;
the charcoal/oxide volcanic palette is artistic. Every retained download
MD5 matched the provider API. See ASSET-SOURCES for exact MD5 and source
links. Legacy axial material set remains unchanged.
 
Actual shader variation uses rotated/warped independent near scans, patch
masks for compact grain, scoria and exposed dark cliffs, correctly rotated
secondary near normal, roughness and material AO where source exists.
Distant cliffs use a separate larger-scale color-only triplanar sample and
lower normal/AO contribution; no new samplers on Compatibility and no
gameplay hazard or terrain changes. All four new maps explicitly mipmapped,
normal import set to GL-normal mode. Downloads add ~10.6MB to source.
 
Actual PBR stage-binding QA 23/23 radial and 23/23 axial. Nine actual
bound color/normal/roughness maps and AO per stage were checked by loaded
resource path, pixel dimensions and image mip chains; physical crater
hazard remains. Native matched software Compatibility renders captured all
three poses; periodic stripes on crater walls are substantially reduced,
and ground and slope materials are visually differentiated. Real inward
path98.675m and heat.15s unchanged, real terrain caster count4/4. No
shader compile errors on actual Compatibility render; same two GL texture
shutdown warnings. Real Forward+ hardware render and GPU frame rate still
need acceptance. The remaining rendering is stylized, especially lava
and distant slope geometry; no claim that this alone reaches AAA.

## Flagship fractured rock geometry pass
Three actual Poly Haven natural rock scan meshes imported from verified
CC0 glTF sources (two 2K textured rock faces, one 1K angular stone).
See `assets/caldera_geology/README.md` and `source-hashes.json` for
authors, provider MD5, derivative triangle counts and geological references.
Existing Boulder01 and Mountainside scans add two further geometry variants.
Each substantial traversable outcrop has exactly the same mesh faces,
transform and scale as its actual static Jolt collision shape. No invisible
blockers. Tiny sub-tire-scale local clasts are decorative, not score targets.
Four small local fumaroles and ballistic cinders originate at actual
lava SDF sites; a separate world atmosphere owns large plume/sky effects.

An actual first matched native software render exposed a visual flaw:
low-footprint seating buried the scans in steep crater terrain, leaving
tiny texture-like patches. That visual candidate was rejected. Final
seating samples transformed source faces versus exact collision terrain,
takes an exposure quantile and rejects placements without actual embedded
support or adequate exposure. Larger exposed fractured crags, a separate
mid-flank allocation and cooler charcoal/grey/oxide material palette
replace the conservative first pass.

Actual final headless QA 16/16 with 52 solid scanned rock objects
(27 near/25 mid), 328983 exact collision triangles within330k limit and
60.84% mean sampled scan exposure; every placement retains≥15% embedded
support and≥30% exposed faces. 41 imported scan materials actually bind
color, GL normal, roughness and packed AO. Twelve actual Jolt rays hit
visible scanned triangles, all rocks excluded from active lava and the
immediate launch crown. Ordinary real inward launch still contacted lava
at98.356m path and .125s heat. A second real overlay QA with water's exact
rugged Caldera profile4610a4d also passes16/16 (52 rocks,329383 exact
triangles,61.05% exposure, identical inward launch). This proves seat
geometry and combined physics, not a hardware GPU visual or radial career
gate acceptance. Actual final native matched wide/release/real inward
frames and additional camera-only crag detail are required for art review.

Independent actual uninterrupted natural western compass launch using the
refined scan field plus exact rugged profile4610a4d: 8/8 assertions.
Real path1415.95m, elapsed102.81s, max radial progress1245.12m, peak
17.63m/s (~63.47km/h), lava exposure .5833s, supported sleeping rest
2.0083s, zero final linear/rim speed and drift. 22 streamed physical tile
builds, 18 prefetch hits/4 misses. Score1025, zero actual target hits; no
career clear claim. General descent causal trace validator passes.

Final native software Compatibility fixture: all four images saved,
52 actual physical scanned rock objects, 192 cosmetic sub-tire-scale
talus clasts and four local fumaroles in actual rendered scene. Four
terrain casters retained. Same actual inward path98.675m and heat.15s as
previous matched camera fixture. Additional camera-only close view shows
an actual source crag (VolcanicOutcrop_001_inner_fracture); the tire is
not teleported. No shader compile errors. Existing two GL texture
shutdown warnings and six ObjectDB instances logged at engine shutdown.
The refined source exposes considerably more fractured rock face than
the rejected buried first pass; a close-up shows layered scan geometry.
However the earlier smooth crater height and warm sunset still dominate
the wide view. This is validated physical scanned rock scenery, not
overall photoreal flagship acceptance. Combine actual rugged terrain,
neutral calibrated sky/atmosphere and broader volcanic dressing before
judging a final integrated hardware Forward+ build.
