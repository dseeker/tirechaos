extends SceneTree
## Actual ordinary READY, full selected field source census from resident
## MultiMesh transforms. No texture inference, pose change or score injection.
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _k(p:Vector2)->Vector2i:return Vector2i(roundi(p.x*100.0),roundi(p.y*100.0))
func run()->void:
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual ordinary Irish READY zero ledger")
	var before:Vector3=game.tire.global_position
	var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var mosaic:Node3D=meadow.mosaic
	var broad:Node3D=mosaic.broad
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_field_patchwork_review")
	var network:IrishFieldPatchwork=broad.field_patchwork
	ck(expected==is_instance_valid(network),"actual independent field network default/positive availability")
	var observed_roots:=0;var observed_triangles:=0;var root_errors:=0;var wet:=0;var max_seating:=0.0;var actual_selected:Dictionary={};var actual_types:Dictionary={}
	var lookup:Dictionary={}
	for rows in broad.plans.values():
		for row in rows:
			var p:Vector2=row.p
			lookup[_k(p)]=row
	for tile in broad.far_tiles.values():
		for child in tile.node.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null or node.multimesh==null:continue
			var mm:=node.multimesh
			observed_roots+=mm.instance_count
			observed_triangles+=mm.instance_count*floori(float(mm.mesh.get_faces().size())/3.0)
			for i in mm.instance_count:
				var transform:Transform3D=node.global_transform*mm.get_instance_transform(i)
				var p:=Vector2(transform.origin.x,transform.origin.z)
				if world.in_lake(p.x,p.y):wet+=1
				max_seating=maxf(max_seating,absf(transform.origin.y-world.surface_fx_height(p.x,p.y)))
				var key:=_k(p);var row:Dictionary=lookup.get(key,{})
				if row.is_empty():
					for x in range(-1,2):
						for z in range(-1,2):
							if lookup.has(key+Vector2i(x,z)):row=lookup[key+Vector2i(x,z)]
				if row.is_empty() or p.distance_to(row.p)>.016:
					root_errors+=1;continue
				if row.has("field_edge_id"):
					var id:String=row.field_edge_id
					if not actual_selected.has(id):actual_selected[id]=[]
					actual_selected[id].append({"p":p,"arc":float(row.field_arc_m),"lateral":float(row.field_lateral_m),"radius":float(row.radius)})
				if row.has("field_patch_type"):
					var kind:=String.num_int64(int(row.field_patch_type))
					actual_types[kind]=int(actual_types.get(kind,0))+1
	var source:Dictionary=broad.snapshot()
	ck(observed_roots==source.allocated_far_plants and observed_triangles==source.allocated_far_triangles and root_errors==0,"actual whole-map source far allocated MultiMesh roots and source topology exact")
	ck(wet==0 and max_seating<=.055 and mosaic.find_children("*","CollisionObject3D",true,false).is_empty(),"every actual settled source far root dry and zero mosaic physical bodies")
	var actual_arc_rows:Array=[];var actual_junctions:=0;var actual_edge_roots:=0;var actual_coverage:=0.0;var actual_total:=0.0;var actual_largest:=0.0;var shared_type_samples:=0;var shared_type_errors:=0
	var network_snapshot:Dictionary={}
	if expected and is_instance_valid(network):
		network_snapshot=network.snapshot()
		var nominal_edges:=0
		for id:String in network.edges:
			var selected:Array=actual_selected.get(id,[])
			if selected.size()>=4:nominal_edges+=1
			actual_edge_roots+=selected.size()
			var row:=network._edge_coverage(id,selected)
			actual_arc_rows.append(row);actual_total+=float(row.allowed_arc_m);actual_coverage+=float(row.actual_root_covered_arc_m);actual_largest=maxf(actual_largest,float(row.largest_non_gate_gap_m))
		for j in network.junctions.values():
			var count:=0;var p:Vector2=j.p
			for id:String in j.edges:
				var nearest:=INF
				for root_row in actual_selected.get(id,[]):nearest=minf(nearest,p.distance_to(root_row.p))
				if nearest<=4.0:count+=1
			if count>=3:actual_junctions+=1
		ck(actual_edge_roots==network_snapshot.actual_selected_edge_roots and nominal_edges==network_snapshot.actual_selected_edges and actual_junctions==network_snapshot.actual_selected_junctions,"actual source geometry retained field edges and junctions match measured network")
		ck(actual_types==network_snapshot.actual_selected_field_types and actual_types.size()>0,"actual source geometry field-interior botanical variation")
		ck(absf(actual_coverage-float(network_snapshot.total_actual_covered_arc_m))<.002 and absf(actual_total-float(network_snapshot.total_actual_allowed_arc_m))<.002 and absf(actual_largest-float(network_snapshot.actual_largest_non_gate_gap_m))<.002,"actual retained roots recompute exact geographic arc coverage and ungated gaps")
		var pure:=IrishFieldPatchwork.new()
		ck(pure.configure(world,mosaic.field,false) and pure.sites==network.sites and pure.edges.is_empty(),"actual pure material field type uses exact same source seeds, no geometry")
		var rng:=RandomNumberGenerator.new();rng.seed=92751
		var minimum:Vector2=mosaic.field.minimum;var maximum:Vector2=mosaic.field.maximum
		for i in 1000:
			var p:=Vector2(rng.randf_range(minimum.x,maximum.x),rng.randf_range(minimum.y,maximum.y))
			var a:=pure.sample_field_type(p);var b:=network.sample_field_type(p)
			shared_type_samples+=1
			if a!=b:shared_type_errors+=1
			if world.in_lake(p.x,p.y):
				if a!=Vector3.ZERO:shared_type_errors+=1
			elif absf(a.x+a.y+a.z-1.0)>.00001:shared_type_errors+=1
		ck(shared_type_errors==0,"1000 actual same-source field weights exact normalized dry / zero wet")
	else:ck(actual_selected.is_empty() and actual_types.is_empty(),"stock/negative no field patchwork source rows")
	var body_names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):body_names.append(str(world.get_path_to(child)))
	body_names.sort()
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"visual field census never changes actual tire, score or ledger")
	print("IRISH_FIELD_PATCHWORK_QA "+JSON.stringify({"expected":expected,"actual_source":source,"network":network_snapshot,"actual_allocated_roots":observed_roots,"actual_allocated_triangles":observed_triangles,"actual_root_errors":root_errors,"actual_wet_roots":wet,"actual_max_seating_m":max_seating,"actual_edge_roots":actual_edge_roots,"actual_edge_coverage_rows":actual_arc_rows,"actual_total_allowed_arc_m":actual_total,"actual_total_covered_arc_m":actual_coverage,"actual_global_root_arc_coverage":actual_coverage/maxf(.001,actual_total),"actual_largest_non_gate_gap_m":actual_largest,"actual_degree3_junctions":actual_junctions,"actual_interior_field_types":actual_types,"shared_material_samples":shared_type_samples,"shared_material_errors":shared_type_errors,"actual_world_body_count":body_names.size(),"actual_world_body_names_sha256":JSON.stringify(Array(body_names)).sha256_text(),"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)

