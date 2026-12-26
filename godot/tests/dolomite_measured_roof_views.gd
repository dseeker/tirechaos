extends SceneTree
# Original real mapped-plateau stage and measured source terrain.
# One stage allocation, exact paired camera poses, same geometry/lighting
# except the ordinary building visual meshes. No physical bodies moved.
var game:Node3D
var cam:Camera3D
var habitat:DolomiteSurveyHabitat
var region:DolomiteSurveyTerrain
var plateau:DolomiteMappedPlateau
var output:=""
var pairs:Array[Dictionary]=[]
var pose_records:Array[Dictionary]=[]
var swapped:Array[Dictionary]=[]
var saved:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func fail(reason:String)->void:
	printerr("DOLOMITE DSM CAPTURE FAILURE ",reason)
	quit(1)
const IDS:=[1006994,1141438,1142484,1151781]
var clearance_records:Array[Dictionary]=[]
func build_comparison()->bool:
	var authored:=DolomiteMappedArchitecture.new()
	for id in IDS:
		if not plateau.buildings.has(id):return false
		var record:Dictionary=plateau.buildings[id].source
		var body:StaticBody3D=plateau.buildings[id].body
		var center:=Vector2(record.center_xz[0],record.center_xz[1])
		var base:float=game.world.surface_fx_height(center.x,center.y)
		if absf(body.position.y-base)>.0001:return false
		var points:=PackedVector2Array()
		var heights:=PackedFloat32Array()
		for q in record.world_xz:
			var p:=Vector2(q[0],q[1]);points.append(p-center)
			heights.append(game.world.surface_fx_height(p.x,p.y)-base)
		var measured_shell:MeshInstance3D=body.get_node("MappedFootprintExterior")
		var measured_detail:MeshInstance3D=body.get_node_or_null("AuthoredFacadeWindowsTrim")
		var collider:CollisionShape3D=body.get_node("ExactAuthoredExteriorCollider")
		var holder:=StaticBody3D.new()
		var result:Dictionary=authored.build(holder,points,heights,Vector2(record.ridge_axis[0],record.ridge_axis[1]).normalized(),id,str(record.use),float(record.area_m2))
		var cc:CollisionShape3D=holder.get_node("ExactAuthoredExteriorCollider")
		var baseline_shape:ConcavePolygonShape3D=cc.shape
		var measured_shape:ConcavePolygonShape3D=collider.shape
		if baseline_shape.get_faces()==measured_shape.get_faces() or result.roof_source!="authored":
			holder.free();return false
		var baseline_shell:MeshInstance3D=holder.get_node("MappedFootprintExterior")
		var baseline_detail:MeshInstance3D=holder.get_node_or_null("AuthoredFacadeWindowsTrim")
		holder.remove_child(baseline_shell);baseline_shell.name="BaselineComparisonShell";baseline_shell.visible=false;body.add_child(baseline_shell)
		if is_instance_valid(baseline_detail):
			holder.remove_child(baseline_detail);baseline_detail.name="BaselineComparisonDetail";baseline_detail.visible=false;body.add_child(baseline_detail)
		holder.free()
		if body.find_children("*","CollisionShape3D",true,false).size()!=1:return false
		swapped.append({"id":id,"original":baseline_shell,"original_detail":baseline_detail,"candidate":measured_shell,"candidate_detail":measured_detail,"body":body,"collider":collider,"original_shape":baseline_shape,"measured_shape":measured_shape,"old_geometry":result,"new_geometry":plateau.buildings[id].geometry})
		print("DSM STAGE BUILT ",id," old_eave=",result.authored_eave_m," measured_eave=",plateau.buildings[id].geometry.authored_eave_m," mode=",plateau.buildings[id].geometry.roof_source)
	return swapped.size()==4
func show_craft(value:bool)->void:
	for pair in swapped:
		pair.original.visible=not value
		if is_instance_valid(pair.original_detail):pair.original_detail.visible=not value
		pair.candidate.visible=value
		if is_instance_valid(pair.candidate_detail):pair.candidate_detail.visible=value
		pair.collider.shape=pair.measured_shape if value else pair.original_shape

func physical_probe(item:Dictionary)->Dictionary:
	# Actual physics-space ray against live static building and three
	# tire-sized sphere positions walking a frontage outside its footprint.
	# Tests only local clearance (not a complete tire run).
	var body:StaticBody3D=item.body
	var record:Dictionary=plateau.buildings[item.id].source
	var poly:PackedVector2Array=plateau.buildings[item.id].poly
	var center:=Vector2(record.center_xz[0],record.center_xz[1])
	if not Geometry2D.is_point_in_polygon(center,poly):
		var indices:=Geometry2D.triangulate_polygon(poly)
		if indices.size()<3:return {}
		center=(poly[indices[0]]+poly[indices[1]]+poly[indices[2]])/3.
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(center.x,body.position.y+25.,center.y),Vector3(center.x,body.position.y-2.,center.y),body.collision_layer)
	ray.hit_back_faces=true
	var space:PhysicsDirectSpaceState3D=game.world.get_world_3d().direct_space_state
	var roof:=space.intersect_ray(ray)
	if roof.is_empty() or roof.collider!=body:return {}
	var xmax:float=-INF
	var zmin:float=INF
	var zmax:float=-INF
	for p in poly:
		xmax=maxf(xmax,p.x);zmin=minf(zmin,p.y);zmax=maxf(zmax,p.y)
	var sphere:=SphereShape3D.new();sphere.radius=.40
	var spots:Array[Dictionary]=[]
	for factor in [.20,.50,.80]:
		var z:=lerpf(zmin,zmax,float(factor))
		var x:=xmax+1.5
		var y:float=game.world.surface_fx_height(x,z)+.75
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,Vector3(x,y,z));q.collision_mask=body.collision_layer
		var blocked:=false
		for hit in space.intersect_shape(q,32):
			if hit.collider==body:blocked=true
		spots.append({"position":LabTrace.vec(Vector3(x,y,z)),"building_clear":not blocked})
	var facade:=PhysicsRayQueryParameters3D.create(Vector3(xmax+2.,body.position.y+1.,center.y),Vector3(center.x,body.position.y+1.,center.y),body.collision_layer)
	var face:=space.intersect_ray(facade)
	return {"roof_hit_y":roof.position.y,"roof_position":LabTrace.vec(roof.position),"exterior_sphere":spots,"wall_hit":not face.is_empty() and face.collider==body}

func probe_physics()->bool:
	for item in swapped:
		var old:Dictionary={}
		var next:Dictionary={}
		for mode in ["baseline","measured"]:
			show_craft(mode=="measured")
			await ticks(3)
			var result:=physical_probe(item)
			if result.is_empty():printerr("DSM live ray missing ",item.id," ",mode);return false
			if mode=="baseline":old=result
			else:next=result
		var clear:=true
		for row in old.exterior_sphere:clear=clear and row.building_clear
		for row in next.exterior_sphere:clear=clear and row.building_clear
		var delta:=float(next.roof_hit_y)-float(old.roof_hit_y)
		# Roof center must agree with the live changed geometry; the
		# gable shape itself may have a different ridge axis/peak.
		var old_expected:float=item.body.position.y+float(item.old_geometry.authored_eave_m)+float(item.old_geometry.authored_rise_m)
		var next_expected:float=item.body.position.y+float(item.new_geometry.authored_eave_m)+float(item.new_geometry.authored_rise_m)
		var heights_ok:bool=float(old.roof_hit_y)<=old_expected+.08 and float(next.roof_hit_y)<=next_expected+.08 and absf(delta)>.15
		clearance_records.append({"id":item.id,"baseline":old,"measured":next,"roof_hit_delta_m":delta,"exterior_building_clear":clear,"roof_heights_changed":heights_ok})
		print("DSM LIVE PHYSICS ",JSON.stringify(clearance_records.back()))
		if not clear or not heights_ok:return false
	return clearance_records.size()==4

func selected_center(ids:Array)->Vector3:
	var center:=Vector3.ZERO
	for id in ids:
		var body:StaticBody3D=plateau.buildings[int(id)].body
		center+=body.position
	return center/float(ids.size())
func choose_eye(look:Vector3,distance:float,height:float,start_angle:float,ids:Array)->Dictionary:
	# Deterministic view selection from surveyed ground/footprint occlusion,
	# before either visual is displayed. Same actual camera for both.
	var center:=Vector2(look.x,look.z)
	var best:Dictionary={}
	var bounds:=Rect2(region.minimum,region.dimensions())
	for k in 12:
		var angle:=start_angle+TAU*float(k)/12.
		var e:=center+Vector2(cos(angle),sin(angle))*distance
		if not bounds.has_point(e):continue
		var eh:float=maxf(region.height(e.x,e.y)+height,look.y+height*.42)
		var eye:=Vector3(e.x,eh,e.y)
		var clearance:=INF
		var other:=false
		for i in range(1,17):
			var t:=float(i)/18.
			var p:=eye.lerp(look,t)
			clearance=minf(clearance,p.y-region.height(p.x,p.z))
			for id in plateau.buildings:
				if int(id) in ids:continue
				if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),plateau.buildings[id].poly):
					var body:StaticBody3D=plateau.buildings[id].body
					var geometry:Dictionary=plateau.buildings[id].geometry
					if p.y<body.position.y+float(geometry.authored_eave_m)+float(geometry.authored_rise_m):other=true
		var score:=minf(clearance,4.0)-(12.0 if other else 0.0)-absf(eye.y-look.y)*.035-float(k)*.025
		if best.is_empty() or score>float(best.score):best={"eye":eye,"clearance":clearance,"other_footprint":other,"score":score,"orientation_index":k}
	return best
func capture_pair(name:String,ids:Array,distance:float,height:float,fov:float,angle:float)->bool:
	for id in ids:
		if not plateau.buildings.has(int(id)):
			printerr("missing source building ",id);return false
	var look:=selected_center(ids)+Vector3.UP*2.7
	var choice:=choose_eye(look,distance,height,angle,ids)
	if choice.is_empty():return false
	var eye:Vector3=choice.eye
	game.world.sync_region(eye,Vector3.ZERO)
	habitat.sync(eye,Vector3.ZERO,true)
	if is_instance_valid(habitat.dense_forest):habitat.dense_forest.sync_view(eye,game.tire.global_position,true)
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var pose:=cam.global_transform
	pose_records.append({"name":name,"ids":ids,"eye":LabTrace.vec(eye),"look":LabTrace.vec(look),"fov":fov,"clearance_m":choice.clearance,"other_footprint":choice.other_footprint,"orientation_index":choice.orientation_index})
	for mode in ["baseline","measured"]:
		show_craft(mode=="measured")
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		if not cam.global_transform.is_equal_approx(pose) or cam.fov!=fov:return false
		var image:=root.get_texture().get_image()
		if image==null or image.is_empty():return false
		var directory:=output.path_join(mode)
		DirAccess.make_dir_recursive_absolute(directory)
		var status:=image.save_png(directory.path_join(name+".png"))
		if status!=OK:return false
		saved+=1
		print("DOLOMITE DSM NATIVE FRAME ",mode," ",name," save=",status," pixels=",image.get_width(),"x",image.get_height()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov," renderer=",RenderingServer.get_current_rendering_method())
		RenderingServer.render_loop_enabled=false
	show_craft(true)
	return true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":fail("requires actual native framebuffer and explicit output");return
	if not "--capture-mode" in OS.get_cmdline_user_args():fail("requires isolated capture mode");return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);await ticks(4)
	for i in 2:
		game.career.progress.clean_stars[i]=2
		game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not game._career_set_stage(2,CareerProgress.Mode.CAREER):fail("actual surveyed Dolomite stage unavailable");return
	await ticks(5)
	habitat=game.world.regional_upland_landscape as DolomiteSurveyHabitat
	region=game.world.regional_profile as DolomiteSurveyTerrain
	if not is_instance_valid(region) or not is_instance_valid(habitat) or not is_instance_valid(habitat.mapped_plateau):fail("requires actual source mapped plateau");return
	plateau=habitat.mapped_plateau
	if plateau.buildings.size()!=55 or not plateau.buildings.has(1015228) or not plateau.buildings.has(1014958):fail("expected original 55 source structures");return
	var original_snapshot:=plateau.snapshot()
	var tire_pose:Transform3D=game.tire.global_transform
	var tire_velocity:Vector3=game.tire.linear_velocity
	game.tire.freeze=true
	cam=game.camera
	game.set_process(false);game.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false)
	cam.attributes=null # non-photometric native GL diagnostic lens
	cam.make_current();hide_canvas(root)
	if original_snapshot.roof_dsm_inferred_shape_count!=1 or original_snapshot.roof_dsm_height_calibrated_count!=3:fail("real loaded stage expected all four confidence candidates");return
	if not build_comparison():fail("actual candidate collider/geometry parity");return
	paused=true
	# Enable server synchronization for shape swaps while gameplay remains paused.
	PhysicsServer3D.set_active(true)
	if not await probe_physics():fail("actual roof collision and local exterior clearance");return
	PhysicsServer3D.set_active(false)
	pairs=[
		{"name":"01-1006994-ground","ids":[1006994],"distance":18.,"height":2.1,"fov":60.,"angle":1.5},
		{"name":"02-1006994-raised","ids":[1006994],"distance":23.,"height":7.,"fov":56.,"angle":2.8},
		{"name":"03-1141438-ground","ids":[1141438],"distance":13.,"height":2.1,"fov":60.,"angle":2.5},
		{"name":"04-1141438-raised","ids":[1141438],"distance":19.,"height":6.,"fov":58.,"angle":.3},
		{"name":"05-1142484-ground","ids":[1142484],"distance":14.,"height":2.1,"fov":60.,"angle":2.7},
		{"name":"06-1142484-raised","ids":[1142484],"distance":20.,"height":6.,"fov":58.,"angle":.4},
		{"name":"07-1151781-ground","ids":[1151781],"distance":14.,"height":2.1,"fov":60.,"angle":2.7},
		{"name":"08-1151781-raised","ids":[1151781],"distance":20.,"height":6.,"fov":58.,"angle":.4}
	]
	for pair in pairs:
		if not await capture_pair(pair.name,pair.ids,pair.distance,pair.height,pair.fov,pair.angle):fail(pair.name);return
	var colliders_same:=true
	for item in swapped:
		colliders_same=colliders_same and item.collider.shape==item.measured_shape and item.body.find_children("*","CollisionShape3D",true,false).size()==1
	var tire_same:bool=game.tire.global_transform.is_equal_approx(tire_pose) and game.tire.linear_velocity.is_equal_approx(tire_velocity)
	var after_snapshot:=plateau.snapshot()
	var built_same:bool=original_snapshot.built==after_snapshot.built and original_snapshot.physical_collider_triangles==after_snapshot.physical_collider_triangles and original_snapshot.windows==after_snapshot.windows
	var report:Dictionary={"actual_frame_count":saved,"expected":pairs.size()*2,"paired_poses":pose_records,"actual_stage":"Dolomite surveyed mapped plateau","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"software_device":RenderingServer.get_video_adapter_name(),"desktop_geometry_pilot":true,"webgl_proof":false,"forward_plus_proof":false,"original_buildings":int(original_snapshot.built),"swapped_ordinary_buildings":swapped.size(),"live_clearance_records":clearance_records,"protected_landmarks":[1015228,1014958],"measured_colliders_restored":colliders_same,"tire_unchanged":tire_same,"source_layout_unchanged":built_same,"capture_only":true}
	var file:=FileAccess.open(output.path_join("matched-metadata.json"),FileAccess.WRITE)
	if file==null:fail("metadata");return
	file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("DOLOMITE DSM NATIVE PROOF ",JSON.stringify(report))
	game.free();await process_frame;RenderingServer.render_loop_enabled=true
	quit(0 if saved==pairs.size()*2 and colliders_same and tire_same and built_same else 1)
