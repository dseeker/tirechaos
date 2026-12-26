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
	printerr("DOLOMITE CRAFT CAPTURE FAILURE ",reason)
	quit(1)
func build_comparison()->bool:
	var craft:Variant=DolomiteMappedArchitecture.new()
	craft.craft=true
	# Desktop mesh detail pilot, displayed with native Compatibility
	# software renderer. This is NOT a Web profile or Forward+ result.
	craft.craft_web_budget=false
	for key in plateau.buildings:
		var id:=int(key)
		if id in [1015228,1014958]:continue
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
		var baseline_shell:MeshInstance3D=body.get_node("MappedFootprintExterior")
		var baseline_detail:MeshInstance3D=body.get_node_or_null("AuthoredFacadeWindowsTrim")
		var baseline_collider:CollisionShape3D=body.get_node("ExactAuthoredExteriorCollider")
		var holder:=StaticBody3D.new()
		var result:Dictionary=craft.build(holder,points,heights,Vector2(record.ridge_axis[0],record.ridge_axis[1]).normalized(),id,str(record.use),float(record.area_m2))
		var cc:CollisionShape3D=holder.get_node("ExactAuthoredExteriorCollider")
		if cc.shape.get_faces()!=baseline_collider.shape.get_faces() or result.windows!=plateau.buildings[id].geometry.windows:
			holder.free();return false
		# Transfer only real generated visuals. The holder never enters
		# the SceneTree and its collider is freed, not added.
		var new_shell:MeshInstance3D=holder.get_node("MappedFootprintExterior")
		var new_detail:MeshInstance3D=holder.get_node_or_null("AuthoredFacadeWindowsTrim")
		holder.remove_child(new_shell);new_shell.name="CraftComparisonShell";new_shell.visible=false;body.add_child(new_shell)
		if is_instance_valid(new_detail):
			holder.remove_child(new_detail);new_detail.name="CraftComparisonDetail";new_detail.visible=false;body.add_child(new_detail)
		holder.free()
		if body.find_children("*","CollisionShape3D",true,false).size()!=1:return false
		swapped.append({"id":id,"original":baseline_shell,"original_detail":baseline_detail,"candidate":new_shell,"candidate_detail":new_detail,"body":body,"collider":baseline_collider,"original_faces":baseline_collider.shape.get_faces()})
		print("CRAFT BUILDING ",id," exact_faces=",baseline_collider.shape.get_faces().size()," baseline_close=",plateau.buildings[id].geometry.detail_triangles," candidate_close=",result.detail_triangles)
	return swapped.size()==plateau.buildings.size()-2 and swapped.size()>0
func show_craft(value:bool)->void:
	for pair in swapped:
		pair.original.visible=not value
		if is_instance_valid(pair.original_detail):pair.original_detail.visible=not value
		pair.candidate.visible=value
		if is_instance_valid(pair.candidate_detail):pair.candidate_detail.visible=value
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
	var look:=selected_center(ids)+Vector3.UP*(2.5 if distance<40. else 3.5)
	var choice:=choose_eye(look,distance,height,angle,ids)
	if choice.is_empty():return false
	var eye:Vector3=choice.eye
	game.world.sync_region(eye,Vector3.ZERO)
	habitat.sync(eye,Vector3.ZERO,true)
	if is_instance_valid(habitat.dense_forest):habitat.dense_forest.sync_view(eye,game.tire.global_position,true)
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var pose:=cam.global_transform
	pose_records.append({"name":name,"ids":ids,"eye":LabTrace.vec(eye),"look":LabTrace.vec(look),"fov":fov,"clearance_m":choice.clearance,"other_footprint":choice.other_footprint,"orientation_index":choice.orientation_index})
	for mode in ["baseline","crafted"]:
		show_craft(mode=="crafted")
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
		print("DOLOMITE CRAFT NATIVE FRAME ",mode," ",name," save=",status," pixels=",image.get_width(),"x",image.get_height()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov," renderer=",RenderingServer.get_current_rendering_method())
		RenderingServer.render_loop_enabled=false
	show_craft(false)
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
	cam=game.camera
	game.set_process(false);game.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false)
	cam.attributes=null # non-photometric native GL diagnostic lens
	cam.make_current();hide_canvas(root)
	if not build_comparison():fail("actual candidate collider/geometry parity");return
	paused=true
	pairs=[
		{"name":"01-near-agricultural-timber","ids":[1151781],"distance":15.5,"height":3.0,"fov":59.0,"angle":2.7},
		{"name":"02-near-service-stone","ids":[1006994],"distance":20.5,"height":4.0,"fov":57.0,"angle":1.5},
		{"name":"03-mid-hut-pair","ids":[1138808,1149926],"distance":43.0,"height":8.0,"fov":53.0,"angle":2.5},
		{"name":"04-wide-alpine-settlement","ids":[1142484,1142296,1152071,1150277],"distance":125.0,"height":28.0,"fov":58.0,"angle":2.7}
	]
	for pair in pairs:
		if not await capture_pair(pair.name,pair.ids,pair.distance,pair.height,pair.fov,pair.angle):fail(pair.name);return
	var colliders_same:=true
	for item in swapped:
		colliders_same=colliders_same and item.collider.shape.get_faces()==item.original_faces and item.body.find_children("*","CollisionShape3D",true,false).size()==1
	var tire_same:bool=game.tire.global_transform.is_equal_approx(tire_pose) and game.tire.linear_velocity.is_equal_approx(tire_velocity)
	var after_snapshot:=plateau.snapshot()
	var built_same:bool=original_snapshot.built==after_snapshot.built and original_snapshot.physical_collider_triangles==after_snapshot.physical_collider_triangles and original_snapshot.windows==after_snapshot.windows
	var report:Dictionary={"actual_frame_count":saved,"expected":pairs.size()*2,"paired_poses":pose_records,"actual_stage":"Dolomite surveyed mapped plateau","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"software_device":RenderingServer.get_video_adapter_name(),"desktop_geometry_pilot":true,"webgl_proof":false,"forward_plus_proof":false,"original_buildings":int(original_snapshot.built),"swapped_ordinary_buildings":swapped.size(),"protected_landmarks":[1015228,1014958],"colliders_unchanged":colliders_same,"tire_unchanged":tire_same,"source_layout_unchanged":built_same,"capture_only":true}
	var file:=FileAccess.open(output.path_join("matched-metadata.json"),FileAccess.WRITE)
	if file==null:fail("metadata");return
	file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("DOLOMITE CRAFT NATIVE PROOF ",JSON.stringify(report))
	game.free();await process_frame;RenderingServer.render_loop_enabled=true
	quit(0 if saved==pairs.size()*2 and colliders_same and tire_same and built_same else 1)
