extends SceneTree
## Actual real renderer only: actual MultiMesh driver buffer and native scene
## captures. Dummy headless returns identity by design; never use as proof.
var checks:=0
var failures:=0
var game:Node3D
var world:MountainWorld
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _k(p:Vector2)->Vector2i:return Vector2i(roundi(p.x*100.0),roundi(p.y*100.0))
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float)->Dictionary:
	RenderingServer.render_loop_enabled=false
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+3.0,q.y));cam.fov=65.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape
	geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for j in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","eye":[cam.global_position.x,cam.global_position.y,cam.global_position.z]}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mapped-field-dir="):output=a.trim_prefix("--mapped-field-dir=")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual Forward+ display MultiMesh readback (dummy renderer prohibited)")
	if failures>0:quit(1);return
	var probe:=MultiMesh.new();probe.transform_format=MultiMesh.TRANSFORM_3D;probe.mesh=BoxMesh.new();probe.instance_count=1;probe.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(2.5,7.25,-3.0)))
	ck(probe.get_instance_transform(0).origin==Vector3(2.5,7.25,-3.0) and not probe.buffer.is_empty(),"actual nonidentity driver readback probe")
	if failures>0:quit(1);return
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual ordinary Irish READY zero ledger")
	var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var mosaic:Node3D=meadow.mosaic;var broad:Node3D=mosaic.broad
	var mapped:=broad.field_patchwork as IrishMappedFieldPattern;var authored:=broad.field_patchwork as IrishFieldPatchwork
	var expected_mapped:=ExperimentalFeatures.runtime_requested(&"irish_mapped_field_pattern_review")
	var expected_support:=ExperimentalFeatures.runtime_requested(&"irish_mapped_hedge_canopy_review")
	var expected_authored:=ExperimentalFeatures.runtime_requested(&"irish_field_patchwork_review") and not expected_mapped
	ck(expected_mapped==is_instance_valid(mapped) and expected_authored==is_instance_valid(authored),"actual selected source precedence and explicit negative")
	var all_selected_source:Dictionary={};var support_count:=0;var original_rows:=PackedStringArray();var actual_support_errors:=0
	var core_cells:Dictionary={}
	if is_instance_valid(mapped):
		for offset in range(0,mapped.roots.size(),5):core_cells[Vector2i(mapped.roots.decode_u16(offset),mapped.roots.decode_u16(offset+2))]=true
	var lookup:Dictionary={};var selected:Dictionary={};var observed_roots:=0;var observed_triangles:=0;var errors:=0;var wet:=0;var seat:=0.0;var source_errors:=0;var mapped_count:=0;var authored_edges:Dictionary={};var authored_types:Dictionary={};var mapped_types:Dictionary={}
	for rows in broad.plans.values():
		for row in rows:
			var p:Vector2=row.p;lookup[_k(p)]=row
	for key:Vector2i in broad.far_tiles:
		selected[key]=[]
		for child in broad.far_tiles[key].node.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null or node.multimesh==null:continue
			var mm:=node.multimesh;observed_roots+=mm.instance_count;observed_triangles+=mm.instance_count*floori(float(mm.mesh.get_faces().size())/3.0)
			for i in mm.instance_count:
				var pose:Transform3D=node.global_transform*mm.get_instance_transform(i);var p:=Vector2(pose.origin.x,pose.origin.z);var k:=_k(p);var row:Dictionary=lookup.get(k,{})
				if row.is_empty():
					for x in range(-1,2):
						for z in range(-1,2):
							if lookup.has(k+Vector2i(x,z)):row=lookup[k+Vector2i(x,z)]
				if row.is_empty() or p.distance_to(row.p)>.016:errors+=1;continue
				selected[key].append(row)
				if row.has("mapped_hedge_support_cell"):
					var cell:Vector2i=row.mapped_hedge_support_cell;support_count+=1
					if not is_instance_valid(mapped) or mapped.class_at(p)!=5 or core_cells.has(cell) or mapped._point(cell).distance_to(p)>.016:actual_support_errors+=1
					all_selected_source[cell]={"p":p,"radius":float(row.radius)}
				else:original_rows.append(str(row.id)+"|"+str(pose))
				if row.has("mapped_hedge_cell"):all_selected_source[row.mapped_hedge_cell]={"p":p,"radius":float(row.radius)}
				if world.in_lake(p.x,p.y):wet+=1
				seat=maxf(seat,absf(pose.origin.y-world.surface_fx_height(p.x,p.y)))
				if row.has("mapped_hedge_cell"):
					mapped_count+=1
					if not is_instance_valid(mapped) or mapped.class_at(p)!=5 or mapped._point(row.mapped_hedge_cell).distance_to(p)>.016:source_errors+=1
				if row.has("mapped_field_type"):
					var kind:=str(row.mapped_field_type);mapped_types[kind]=int(mapped_types.get(kind,0))+1
				if row.has("field_edge_id"):
					var id:String=row.field_edge_id
					if not authored_edges.has(id):authored_edges[id]=[]
					authored_edges[id].append({"p":p,"arc":row.field_arc_m,"lateral":row.field_lateral_m,"radius":row.radius})
				if row.has("field_patch_type"):
					var kind:=str(row.field_patch_type);authored_types[kind]=int(authored_types.get(kind,0))+1
	original_rows.sort()
	var snap:Dictionary=broad.snapshot();var network:Dictionary=snap.field_patchwork
	var footprint_eligible:=0;var footprint_covered:=0
	if is_instance_valid(mapped):
		for z in mapped.HEIGHT:
			for x in mapped.WIDTH:
				var cell:=Vector2i(x,z)
				if mapped._class_cell(cell)!=5:continue
				var p:Vector2=mapped._point(cell)
				if not mapped._dry(p):continue
				footprint_eligible+=1;var covered:=false
				for i in range(-2,3):
					for j in range(-2,3):
						var q:=cell+Vector2i(i,j)
						if all_selected_source.has(q) and p.distance_to(all_selected_source[q].p)<=float(all_selected_source[q].radius):covered=true
				if covered:footprint_covered+=1
	ck(actual_support_errors==0 and network.get("source_canopy_review",false)==expected_support,"actual exact non-core class5 support source and flag state")
	if expected_support:
		ck(support_count>=1000 and support_count==network.actual_selected_source_support_roots and footprint_eligible==network.actual_class5_footprint_eligible_pixels and footprint_covered==network.actual_class5_footprint_covered_pixels,"actual driver support roots and independent mapped footprint coverage")
	else:ck(support_count==0,"baseline/explicit negative have no supplemental source roots")
	ck(observed_roots==snap.allocated_far_plants and observed_triangles==snap.allocated_far_triangles and errors==0,"actual all rendered MultiMesh roots match CPU source plan")
	ck(wet==0 and seat<=.055 and mosaic.find_children("*","CollisionObject3D",true,false).is_empty(),"all actual source roots seated dry and no new solid bodies")
	var pure:RefCounted
	var actual_arc:=0.0;var actual_total:=0.0;var actual_junctions:=0;var actual_interior:=0
	if expected_mapped and is_instance_valid(mapped):
		pure=IrishMappedFieldPattern.new();ck(pure.configure(world,mosaic.field,false) and pure.rows_by_tile.is_empty(),"actual mapped pure material class source geometry-free")
		ck(mapped_count==network.actual_selected_roots and source_errors==0 and mapped_count>=3000 and mapped_types==network.actual_selected_field_types and network.retained_eligible_root_fraction>.60,"actual source class5 roots retained and classified interior types match")
		# Independently remeasure actual selected renderer roots in a second exact source instance.
		var independently:=IrishMappedFieldPattern.new();ck(independently.configure(world,mosaic.field),"independent same exact source class geometry")
		independently.measure_selected(selected);var proof:=independently.snapshot()
		ck(proof.actual_selected_roots==network.actual_selected_roots and proof.actual_source_neighbor_roots==network.actual_source_neighbor_roots and proof.retained_eligible_geometric_crown_fraction==network.retained_eligible_geometric_crown_fraction,"actual source neighbor/crown metrics exact from driver roots")
		actual_interior=mapped_types.size()
	elif expected_authored and is_instance_valid(authored):
		pure=IrishFieldPatchwork.new();ck(pure.configure(world,mosaic.field,false) and pure.sites==authored.sites and pure.edges.is_empty(),"actual authored pure material uses exact same source seeds")
		var edge_roots:=0;var max_gap:=0.0
		for id:String in authored.edges:
			var rows:Array=authored_edges.get(id,[]);edge_roots+=rows.size();var report:=authored._edge_coverage(id,rows);actual_arc+=report.actual_root_covered_arc_m;actual_total+=report.allowed_arc_m;max_gap=maxf(max_gap,report.largest_non_gate_gap_m)
		for j in authored.junctions.values():
			var covered:=0
			for id:String in j.edges:
				var near:=INF
				for row in authored_edges.get(id,[]):near=minf(near,Vector2(j.p).distance_to(row.p))
				if near<=4.0:covered+=1
			if covered>=3:actual_junctions+=1
		ck(edge_roots==network.actual_selected_edge_roots and actual_junctions==network.actual_selected_junctions and authored_types==network.actual_selected_field_types,"actual authored geometry, junctions and botanical types match driver readback")
		ck(absf(actual_arc-float(network.total_actual_covered_arc_m))<.002 and absf(actual_total-float(network.total_actual_allowed_arc_m))<.002 and absf(max_gap-float(network.actual_largest_non_gate_gap_m))<.002,"actual authored geographic arc coverage and gaps recomputed")
		actual_interior=authored_types.size()
	else:ck(mapped_count==0 and authored_edges.is_empty() and authored_types.is_empty() and mapped_types.is_empty(),"stock/negative no field-source-only geometry")
	if is_instance_valid(pure):
		var rng:=RandomNumberGenerator.new();rng.seed=92751;var type_errors:=0;var nonzero:=0
		for i in 1000:
			var p:=Vector2(rng.randf_range(-160,1280),rng.randf_range(-480,480));var a:Vector3=pure.sample_field_type(p);var b:Vector3=broad.field_patchwork.sample_field_type(p)
			if a!=b or (world.in_lake(p.x,p.y) and a!=Vector3.ZERO) or (a!=Vector3.ZERO and absf(a.x+a.y+a.z-1.0)>.00001):type_errors+=1
			if a!=Vector3.ZERO:nonzero+=1
		ck(type_errors==0 and nonzero>=800,"1000 actual same-source material weight probes normalized, true wet zero")
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=true
	await process_frame;await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();ck(img!=null and img.save_png(output+"/00-actual-ready.png")==OK,"actual native unchanged READY")
	RenderingServer.render_loop_enabled=false;game.set_process(false);game.set_physics_process(false)
	var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var preview:Array=[]
	for site in [["00-close-hedge",Vector2(90,-107),Vector2(112,-103),2.2],["01-flank",Vector2(45,-85),Vector2(155,-95),6.0],["02-opening-wide",Vector2(15,35),Vector2(270,-20),30.0],["03-middle-hedges",Vector2(290,-120),Vector2(415,-150),14.0],["04-lower-pasture",Vector2(650,120),Vector2(800,60),22.0],["05-far-valley",Vector2(840,-180),Vector2(1050,-210),35.0],["06-far-hills",Vector2(360,190),Vector2(850,-130),110.0],["07-pond-bank",Vector2(130,-58),Vector2(136,-48),2.2],["08-brook-bank",Vector2(292,IrishRegionalTerrain.MEADOWS.river_center(292.0)+8.0),Vector2(310,IrishRegionalTerrain.MEADOWS.river_center(310.0)+9.0),2.6]]:
		preview.append(await _view(cam,site[0],site[1],site[2],site[3]))
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"inspection camera only; actual tire, score and ledger unchanged")
	var body_names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):body_names.append(str(world.get_path_to(child)))
	body_names.sort()
	print("IRISH_MAPPED_CANOPY_NATIVE_QA "+JSON.stringify({"mapped":expected_mapped,"support":expected_support,"actual_support_roots":support_count,"actual_support_source_errors":actual_support_errors,"actual_original_rows_digest":JSON.stringify(Array(original_rows)).sha256_text(),"actual_footprint_eligible":footprint_eligible,"actual_footprint_covered":footprint_covered,"actual_footprint_fraction":float(footprint_covered)/maxf(1.0,footprint_eligible),"authored":expected_authored,"actual_allocated_roots":observed_roots,"actual_allocated_triangles":observed_triangles,"actual_driver_root_errors":errors,"actual_wet_roots":wet,"actual_max_seating_m":seat,"actual_source_class_errors":source_errors,"actual_mapped_roots":mapped_count,"actual_authored_coverage":actual_arc/maxf(.001,actual_total),"actual_junctions":actual_junctions,"actual_interior_types":actual_interior,"network":network,"inspection":preview,"actual_world_body_count":body_names.size(),"actual_world_body_names_sha256":JSON.stringify(Array(body_names)).sha256_text(),"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
