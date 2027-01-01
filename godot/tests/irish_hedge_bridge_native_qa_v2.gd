extends SceneTree
## Actual driver source shrub geometry and real matched camera views.
var world:MountainWorld
var game:Node3D
var output:=""
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _frame(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float,target_height:float)->Dictionary:
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+target_height,q.y));cam.fov=55.
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape;geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for i in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output.path_join(name+".png");var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name);RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","eye_xz":[p.x,p.y],"actual_target_root":[q.x,q.y]}
func _profile(mesh:Mesh)->Array:
	var out:Array=[]
	for i in mesh.get_surface_count():
		var idx:PackedInt32Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX];out.append(idx.size()/3)
	return out
func _key(p:Vector2)->Vector2i:return Vector2i(roundi(p.x*100.0),roundi(p.y*100.0))
func _root_rows(mosaic:Node3D,broad:Node3D,far:bool)->Dictionary:
	var rows:=PackedStringArray();var roots:=0;var triangles:=0;var hedge_roots:=0;var hedge_triangles:=0;var foliage_profiles:Dictionary={};var nearest_root:=Vector2.INF;var anchor:=Vector2(90,-107);var water_errors:=0;var bridge_roots:=0;var bridge_triangles:=0;var bridge_errors:=0;var selected_cells:Dictionary={};var bridge_rows:Array=[];var lookup:Dictionary={};var selected_bounds:Dictionary={};var selected_bridge_bounds:Dictionary={}
	for plan in broad.plans.values():
		for row in plan:lookup[_key(row.p)]=row
	var cells:Dictionary=broad.far_tiles if far else mosaic.live
	for cell in cells.values():
		for child in cell.node.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null or node.multimesh==null:continue
			var mm:=node.multimesh;var id:=int(str(node.name).get_slice("_",1));var faces:=mm.mesh.get_faces().size()/3;roots+=mm.instance_count;triangles+=mm.instance_count*faces
			var hedge:bool=id>=0 and id<mosaic.models.size() and int(mosaic.models[id].role)==0
			if hedge:
				hedge_roots+=mm.instance_count;hedge_triangles+=mm.instance_count*faces;foliage_profiles[str(_profile(mm.mesh))]=true
			for i in mm.instance_count:
				var pose:Transform3D=node.global_transform*mm.get_instance_transform(i);var p:=Vector2(pose.origin.x,pose.origin.z);var key:=_key(p);var row:Dictionary=lookup.get(key,{})
				if row.is_empty():
					for x in range(-1,2):
						for z in range(-1,2):
							if lookup.has(key+Vector2i(x,z)):row=lookup[key+Vector2i(x,z)]
				if row.is_empty() or p.distance_to(row.p)>.016:bridge_errors+=1;continue
				if world.in_lake(p.x,p.y):water_errors+=1
				if bool(row.get("mapped_hedge_bridge",false)):
					bridge_roots+=1;bridge_triangles+=faces;bridge_rows.append({"p":p,"row":row})
					selected_bridge_bounds[str(row.bridge_pair_a)+"|"+str(row.bridge_pair_b)]=pose*mm.mesh.get_aabb()
					if not is_instance_valid(broad.hedge_bridge) or not broad.hedge_bridge._source_footprint(p,row.bridge_direction,row.bridge_length,row.bridge_width) or not mosaic._safe(p,row.radius,false,true) or absf(pose.origin.y-world.surface_fx_height(p.x,p.y))>.055:bridge_errors+=1
					continue
				rows.append(str(id)+"|"+str(pose))
				if row.has("mapped_hedge_cell"):
					selected_cells[row.mapped_hedge_cell]=true;selected_bounds[row.mapped_hedge_cell]={"p":p,"bounds":pose*mm.mesh.get_aabb()}
				elif row.has("mapped_hedge_support_cell"):
					selected_cells[row.mapped_hedge_support_cell]=true;selected_bounds[row.mapped_hedge_support_cell]={"p":p,"bounds":pose*mm.mesh.get_aabb()}
				if hedge and p.distance_squared_to(anchor)<nearest_root.distance_squared_to(anchor):nearest_root=p
	for item in bridge_rows:
		var row:Dictionary=item.row;var a:Vector2i=row.bridge_pair_a;var b:Vector2i=row.bridge_pair_b;var d:=b-a
		if (abs(d.x)+abs(d.y))!=1 or broad.mapped_field._class_cell(a)!=5 or broad.mapped_field._class_cell(b)!=5:bridge_errors+=1
		if far and (not selected_cells.has(a) or not selected_cells.has(b)):bridge_errors+=1
	var continuity:=_continuity(selected_bounds,selected_bridge_bounds)
	rows.sort()
	return {"original_root_digest":JSON.stringify(Array(rows)).sha256_text(),"original_roots":rows.size(),"roots":roots,"actual_triangles":triangles,"hedge_roots":hedge_roots,"actual_hedge_triangles":hedge_triangles,"actual_hedge_profiles":foliage_profiles.keys(),"nearest_to_anchor":[nearest_root.x,nearest_root.y],"water_errors":water_errors,"actual_bridge_roots":bridge_roots,"actual_bridge_triangles":bridge_triangles,"actual_bridge_errors":bridge_errors,"actual_selected_old_cells":selected_cells.size(),"actual_projected_source_envelope":continuity}

func _interval(box:AABB,origin:Vector2,direction:Vector2)->Vector2:
	# Projection of actual placed mesh bounds onto the geographic source
	# edge axis. An envelope is NOT leaf segmentation or a solid obstacle.
	var lo:=INF;var hi:=-INF
	for x in [box.position.x,box.end.x]:
		for z in [box.position.z,box.end.z]:
			var v:=Vector2(x,z);var d:float=(v-origin).dot(direction);lo=minf(lo,d);hi=maxf(hi,d)
	return Vector2(lo,hi)

func _continuity(roots:Dictionary,bridges:Dictionary)->Dictionary:
	var edges:=0;var bridged_edges:=0;var reduction_edges:=0;var baseline_gap:=0.0;var actual_gap:=0.0;var baseline_max:=0.0;var actual_max:=0.0
	for cell:Vector2i in roots:
		for delta:Vector2i in [Vector2i(1,0),Vector2i(0,1)]:
			var other:=cell+delta
			if not roots.has(other):continue
			var a:Dictionary=roots[cell];var b:Dictionary=roots[other];var p:Vector2=a.p;var q:Vector2=b.p
			var direction:Vector2=(q-p).normalized()
			if absf(p.distance_to(q)-2.0)>.02:continue
			var l:=_interval(a.bounds,p,direction);var r:=_interval(b.bounds,p,direction)
			var old_gap:=maxf(0.0,r.x-l.y);var after_gap:=old_gap
			var key:=str(cell)+"|"+str(other);edges+=1
			if bridges.has(key):
				bridged_edges+=1
				var m:=_interval(bridges[key],p,direction)
				after_gap=maxf(0.0,m.x-l.y)+maxf(0.0,r.x-m.y)
				after_gap=minf(old_gap,after_gap)
				if old_gap-after_gap>.001:reduction_edges+=1
			baseline_gap+=old_gap;actual_gap+=after_gap;baseline_max=maxf(baseline_max,old_gap);actual_max=maxf(actual_max,after_gap)
	return {"actual_selected_cardinal_edges":edges,"actual_bridged_edges":bridged_edges,"actual_gap_reduction_edges":reduction_edges,"actual_original_axis_envelope_total_gap_m":baseline_gap,"actual_current_axis_envelope_total_gap_m":actual_gap,"actual_original_max_gap_m":baseline_max,"actual_current_max_gap_m":actual_max,"measurement_limit":"actual placed AABB projected onto real class5 edge, not visible alpha/leaf segmentation"}

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hedge-bridge-dir="):output=a.trim_prefix("--hedge-bridge-dir=")
	ck(not output.is_empty() and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ display")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	var probe:=MultiMesh.new();probe.transform_format=MultiMesh.TRANSFORM_3D;probe.mesh=BoxMesh.new();probe.instance_count=1;probe.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(2.5,7.25,-3.0)))
	ck(probe.get_instance_transform(0).origin==Vector3(2.5,7.25,-3.0) and not probe.buffer.is_empty(),"actual nonidentity native driver")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var start:Vector3=game.tire.global_position;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var mosaic:Node3D=meadow.mosaic;var broad:Node3D=mosaic.broad
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_mapped_hedge_bridge_review")
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(broad.mapped_field) and mosaic.hedge_detail_active and is_instance_valid(broad.hedge_bridge)==expected,"actual mapped READY and source detail flag")
	var hedge_id:int=mosaic.roles[0][0];var model:Dictionary=mosaic.hedge_detail_model;var source:Mesh=model.mesh
	var profile:=_profile(source);var source_material:=source.surface_get_material(0) as ShaderMaterial;var atlas:=source_material.get_shader_parameter("leaf_color") as Texture2D;var normal:=source_material.get_shader_parameter("leaf_normal") as Texture2D
	ck(profile[0]==1066 and source.get_faces().size()/3==2554,"actual original source near geometry complete source face count")
	ck(is_instance_valid(atlas) and is_instance_valid(normal) and atlas.get_width()==512,"actual original source foliage atlas and normal bound")
	var far_profile:=_profile(broad.far_models[hedge_id]);ck(far_profile[0]==516,"actual original far foliage source leaves retained versus stock simplified source")
	var actual_far:=_root_rows(mosaic,broad,true);var snap:Dictionary=broad.snapshot()
	ck(actual_far.roots==snap.allocated_far_plants and actual_far.actual_triangles==snap.allocated_far_triangles and actual_far.water_errors==0,"actual all source far geometry and dry root identity")
	var bridge_snap:Dictionary=snap.hedge_bridge
	ck(actual_far.actual_bridge_errors==0 and (actual_far.actual_bridge_roots>=150 and actual_far.actual_bridge_roots<=IrishMappedHedgeBridge.CAP and actual_far.actual_bridge_triangles<=IrishMappedHedgeBridge.ACTUAL_FAR_TRI_CAP and actual_far.actual_bridge_roots==bridge_snap.actual_selected_bridge_roots and actual_far.actual_bridge_triangles==bridge_snap.actual_selected_far_triangles if expected else actual_far.actual_bridge_roots==0),"actual native selected low connecting source roots, exact dry class5 pair/physical clearance and actual triangle cap")
	var q:=Vector2(float(actual_far.nearest_to_anchor[0]),float(actual_far.nearest_to_anchor[1]));ck(q.is_finite(),"actual existing nearest selected hedge source root")
	var frames:Array=[];game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	frames.append(await _frame(cam,"01-actual-hedge-close",q+Vector2(-3.2,-1.3),q,1.35,.72))
	var actual_near:=_root_rows(mosaic,broad,false);var ms:Dictionary=mosaic.snapshot()
	ck(actual_near.hedge_roots>0 and actual_near.water_errors==0,"actual native near foliage roots exist and dry")
	ck(actual_near.actual_triangles==ms.triangles and actual_near.actual_bridge_errors==0 and actual_near.actual_bridge_roots==ms.actual_near_bridge_roots and actual_near.actual_bridge_triangles==ms.actual_near_bridge_render_triangles and (actual_near.actual_bridge_roots>0 if expected else actual_near.actual_bridge_roots==0),"actual same selected low bridge source roots native near, original near budget")
	frames.append(await _frame(cam,"02-actual-hedge-medium",q+Vector2(-13.0,-6.0),q,2.2,.7))
	frames.append(await _frame(cam,"03-actual-field-contour",Vector2(200,-150),Vector2(310,-115),5.0,1.0))
	frames.append(await _frame(cam,"04-actual-far-hedge-network",Vector2(220,-160),Vector2(610,-36),28.0,.6))
	var field_eye:=Vector2(220,-160);var field_direction:=Vector2(390,124).normalized()
	for distance:float in [50.0,100.0,250.0,500.0]:
		var target:=field_eye+field_direction*distance
		var name:="field-source-range-%03d"%int(distance)
		frames.append(await _frame(cam,name,field_eye,target,clampf(distance*.09,4.5,45.0),.7))
	ck(game.tire.global_position==start and game.stage_score==0 and game.career_hits.hits.is_empty() and mosaic.find_children("*","CollisionObject3D",true,false).is_empty(),"camera-only source views never change physical tire or score")
	var names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):names.append(str(world.get_path_to(child)))
	names.sort()
	print("IRISH_HEDGE_BRIDGE_NATIVE_QA "+JSON.stringify({"expected":expected,"actual_far":actual_far,"actual_near":actual_near,"actual_source_profile":profile,"actual_far_profile":far_profile,"actual_source":model.source,"actual_atlas":atlas.resource_path,"actual_atlas_width":atlas.get_width(),"actual_normal":normal.resource_path,"actual_bridge_source":bridge_snap,"actual_far_budget":snap.allocation_far_budget_triangles,"actual_far_extra":snap.actual_hedge_far_extra_triangles,"actual_near_budget":ms.allocation_near_triangles,"actual_near_bridge_budget":ms.actual_near_bridge_budget_triangles,"actual_near_extra":ms.actual_hedge_detail_near_extra_triangles,"body_names_sha256":JSON.stringify(Array(names)).sha256_text(),"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
