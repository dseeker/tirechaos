# Irish Meadows open geography / embedded rock pass (v0.3 candidate)

Isolated from published main 265606df11cef5672bf295f9398b3bf80b337315.

Remove the three long transverse Irish wall bands. Three detached 4–5.5m
remnants follow the downhill direction on unrelated outer field flanks,
well outside the broad central field; 7 independently built and destructible
sections retain source stone construction/physical caps and replay behavior.
All existing shelters/timber and target dynamics unchanged. No replacement
walls, corridor, edge rails or altered physical terrain.

Re-use existing six authentic farm stone variants and the boulder scan.
38 worn embedded stones with visible maximum protrusion 2.5–9.5cm relative to
the original actual 2m triangulated ground; 9 weathered 12–24cm, 6 sparse
larger side outcrops and three original hazard identities on outer flanks.
10 genuine small loose pebbles remain bounded and seated on the actual
triangulated ground, not floating or auto-raised larger embedded rocks.
Anchored stones use actual same transformed scan triangles for render and
static concave collision (rather than a proxy convex block or sphere). No
new assets, source license unchanged. Source vertex-axis scale and slope
seat preserve actual collision evidence and real impact telemetry.
Placement spans both sides and center, avoids only launch/actual entity
overlaps and nearby rock/trunk sites. No corridor or gameplay force added.

## Initial actual physical verification

Headless Godot 4.8/Jolt geometry checkpoint: all ten geometry assertions
passed; all 56 anchored scans, 7 distinct actual variants, 102,902
collision triangles for complete field, 10 real
loose bodies. 135 actual source-visible rock-ray samples agreed to <0.046mm;
max all transformed render/collider vertices difference <0.009mm.
Minimum embedded depth 12.38cm; max low crest 9.475cm. Every actual wall
collision hull starts more than 46.55m laterally from center. Three fixed
hazard identities retained and ordinary target set conserved.
Full natural child/adult and controlled bump-over tests completed in the final checkpoint below.

Run:
    godot --headless --path godot --editor --import --quit
    godot --headless --path godot --fixed-fps 120 -s res://tests/irish_open_geology_qa.gd
    godot --headless --path godot --fixed-fps 120 -s res://tests/descent_farm_props.gd
    godot --headless --path godot --fixed-fps 120 -s res://tests/scenery_physics_qa.gd

Existing farm/scenery test fixtures deliberately target the new real
fragment orientation and exact concave scanned Irish stone surface;
the actual solver/mesh/contact/replay checks remain required.

## Final actual tests

23/23 new Irish geometry and traversal checks, including six natural full
unmodified release simulations with genuine no-injected scores from actual
starter/adult careers (adult prior eligibility explicitly seeded RAM only).
+30 degree child 13m/s traveled 73.5766m path, 65.1564m downhill and 21.9226m
lateral; adult 13.5m/s traveled 115.4663m path, 100.0632m downhill and 26.1986m
lateral. Opposite and straight releases naturally followed shorter distinct
routes and scores. No stage progression gate fabricated and no guarantee of
clearing; gameplay scoring/target changes are separate. Controlled local
bump tests, explicitly not natural launch proof, use same actual 5.0809cm
visible protrusion stone and 4.5m/s class-correct rigid-body launch, real
Jolt contact and measured movement 0.6163m (child), 0.6126m (adult) beyond
stone apex; both physically clear, not a hard stop, and actual scenery
impact telemetry increments. See full raw QA log.

Other actual regressions: 23/23 relocated side wall and unchanged timber
release/replay (stone fragments move 1.275m; timber 1.717m). 10/10 source
scenery physics (actual scan rock impact 364Ns, trunk 465Ns, loose stone
moves 3.23cm, physical freeze/replay resumes). 6/6 real default fresh-career
Space launch at 12m/s hits B0-LIGHT-01, real collision/mesh disappears, 315
genuine score. Existing farm and scenery assertions adapted for short side
wall orientation and stronger actual scan triangles, not weakened.

Actual 960x540 native software Compatibility 3 matched views in each
published baseline and isolated candidate, exact first two old cross-wall
locations and same close pose x26.4844856262207,z-17.152853012085, real child
carcass visual reference at authored dimensions (not physics/gameplay).
Baseline and after use the same camera transforms, source terrain and same
base materials; visual artifacts from separately authored terrain shader pass
remain in both, not addressed here. Texture/lighting art integration separate.
The images show the two old walls physically absent from open routes and
a real partly buried stone at child tire scale. No real GPU or browser
performance claim; anchored exact scan triangle budget 102,902 for entire
Irish scene. Current Web per-tire physics matches same rock geometry.
Do not substitute the procedural model or remove collision to improve the
screenshots. Reproduce in isolated checkout with non-photometric
Compatibility project settings (restore original project file afterwards):
    godot --rendering-method gl_compatibility --resolution 960x540 --fixed-fps 120 --path godot --script res://benchmarks/descent/irish-open-geology/views.gd -- --out=/tmp/irish-open-views-after
Run same capture script in published baseline and pass
--close=26.4844856262207,-17.152853012085.
