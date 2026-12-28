extends SceneTree
# Deterministic unit reproduction using actual measured Highland source
# cell/eye/tire coordinates from the browser failure. This is coverage
# geometry, not a claim about a new gameplay trajectory.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=3
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):printerr("FAIL legal Highland stage");quit(1);return
	await physics_frame
	var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
	if not is_instance_valid(eco) or not eco.low or not eco.stable_stream:printerr("FAIL exact low stable source required");quit(1);return
	var target_count:int=g.world.targets.get_child_count()
	var digest:String=g.world.regional_upland_landscape.layout_digest()
	var seat:=Vector3(1451.0,118.872459,-529.0)
	var ready:=Vector3(1447.25,119.924858,-522.504822)
	var destination:=Vector3(1454.794556,119.674942,-535.565063)
	var tire_at_hit:=Vector3(1456.921875,118.171318,-528.911621)
	var cell:=Vector2i(182,-69)
	eco.stable_tire=seat
	eco.sync(ready,true)
	# Exact observed 55-root cell is outside the camera-only load radius.
	var d0:=eco._stable_cell_center(cell,2).distance_to(Vector2(ready.x,ready.z))
	var d1:=eco._stable_cell_center(cell,2).distance_to(Vector2(seat.x,seat.z))
	if not (d0>eco._stable_load_radius(2) and d1<=RegionalGroundEcology.TIRE_CLOSE_GUARD_M and eco.stable_layers[2].has(cell)):
		printerr("FAIL missed source close cell before legal eye change ",d0," ",d1," ",JSON.stringify(eco.snapshot()));quit(1);return
	var part:Dictionary=eco.stable_layers[2][cell]
	var ids:Array=[]
	for n in part.nodes:ids.append(n.get_instance_id())
	var count:int=part.count
	var original:Dictionary=eco.snapshot()
	if count!=55 or not original.tire_close_guard_active or original.tire_close_guard_builds<=0:printerr("FAIL exact root content and guard ",count," ",original);quit(1);return
	for i in range(1,17):
		var t:=float(i)/16.0
		eco.stable_tire=seat.lerp(tire_at_hit,t)
		eco.sync(ready.lerp(destination,t))
		if not eco.stable_layers[2].has(cell):printerr("FAIL source cell lost during eye change");quit(1);return
		var cell_ids:Array=[]
		for n in eco.stable_layers[2][cell].nodes:cell_ids.append(n.get_instance_id())
		if ids!=cell_ids:printerr("FAIL source cell reconstructed during eye change");quit(1);return
	var actual:Dictionary=eco.snapshot()
	if actual.near_stream_removed!=original.near_stream_removed or actual.peak_total_instances>4200 or actual.peak_total_triangles>590000 or g.world.targets.get_child_count()!=target_count or g.world.regional_upland_landscape.layout_digest()!=digest:printerr("FAIL unchanged physical source/caps ",actual);quit(1);return
	print("PASS actual source 55 roots preloaded beyond camera shell, stable throughout measured eye route, same node identities; no physical layout changes: ",JSON.stringify({"before":original,"after":actual,"ready_eye_distance":d0,"tire_seat_distance":d1,"root_count":count}))
	quit(0)
