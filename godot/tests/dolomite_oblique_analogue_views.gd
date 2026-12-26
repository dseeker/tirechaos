extends SceneTree
# Actual strict Forward+ same-pose A/B of one optional visual-only analogue.
var g:Node3D
var cam:Camera3D
var p:DolomiteSurveyTerrain
var h:DolomiteSurveyHabitat
var stream:RegionalTerrainStream
var a:DolomiteObliqueAnalogue
var output:=""
var rows:Array[Dictionary]=[]
var saved:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func fail(reason:String)->void:
	printerr("OBLIQUE ANALOGUE FAILED ",reason);quit(1)
func signature()->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	var keys:Array=stream.fine.keys();keys.sort_custom(func(a:Vector2i,b:Vector2i):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for key in keys:
		var tile:Dictionary=stream.fine[key]
		var collider:CollisionShape3D=tile.shape
		var visual:MeshInstance3D=tile.visual
		ctx.update(var_to_bytes([key,collider.get_instance_id(),collider.global_transform,visual.get_instance_id(),visual.mesh.get_instance_id()]))
		if collider.shape is HeightMapShape3D:ctx.update((collider.shape as HeightMapShape3D).map_data.to_byte_array())
		elif collider.shape is ConcavePolygonShape3D:ctx.update((collider.shape as ConcavePolygonShape3D).get_faces().to_byte_array())
	for target in g.world.targets.get_children():
		if target is Node3D:ctx.update(var_to_bytes([target.get_instance_id(),target.global_transform]))
	for id in h.mapped_plateau.buildings:
		var body:StaticBody3D=h.mapped_plateau.buildings[id].body
		var col:CollisionShape3D=body.get_node("ExactAuthoredExteriorCollider")
		ctx.update(var_to_bytes([id,body.global_transform,col.shape.get_instance_id()]))
	ctx.update(h.dense_forest.field_digest.to_utf8_buffer())
	return ctx.finish().hex_encode()

func ray()->Dictionary:
	var w:Vector3=a.global_position
	var n:=a.measured_normal
	var query:=PhysicsRayQueryParameters3D.create(w+n*30.,w-n*30.)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():return {}
	return {"pos":LabTrace.vec(hit.position),"normal":LabTrace.vec(hit.normal),"rid":str(hit.rid)}
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->bool:
	g.world.sync_region(eye,Vector3.ZERO)
	h.sync(eye,Vector3.ZERO,true);h.dense_forest.sync_view(eye,g.tire.global_position,true)
	await ticks(3)
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var pose:=cam.global_transform
	var before:=signature()
	var sun:DirectionalLight3D=g.world.find_children("*","DirectionalLight3D",true,false)[0]
	var sun_pose:=sun.global_transform
	var tire_pose:Transform3D=g.tire.global_transform
	var ray_before:=ray()
	if ray_before.is_empty():printerr("actual collision ray absent");return false
	for variant in ["baseline","analogue"]:
		var here:=output.path_join(variant);DirAccess.make_dir_recursive_absolute(here)
		a.visible=variant=="analogue"
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		if before!=signature() or not cam.global_transform.is_equal_approx(pose) or cam.fov!=fov or not sun.global_transform.is_equal_approx(sun_pose) or not g.tire.global_transform.is_equal_approx(tire_pose) or ray()!=ray_before:
			printerr("geometry/camera/lighting/collision invariance failed ",name);return false
		var img:=root.get_texture().get_image()
		if img==null or img.is_empty():return false
		var status:=img.save_png(here.path_join(name+".png"))
		if status!=OK:return false
		saved+=1
		print("OBLIQUE NATIVE ",name," ",variant," renderer=",RenderingServer.get_current_rendering_method()," geometry_sha=",before," pixels=",img.get_width(),"x",img.get_height())
		RenderingServer.render_loop_enabled=false
	rows.append({"name":name,"eye":LabTrace.vec(eye),"look":LabTrace.vec(look),"fov":fov,"same_actual_geometry_and_layout_sha":before,"identical_pose":true,"physical_ray":ray_before})
	return true
func run()->void:
	for flag in OS.get_cmdline_user_args():
		if flag.begins_with("--capture-dir="):output=flag.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":
		fail("strict actual Forward+ Vulkan framebuffer required");return
	if not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		fail("physical light units must remain enabled");return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):fail("actual surveyed career stage");return
	await ticks(5)
	p=g.world.regional_profile as DolomiteSurveyTerrain;h=g.world.regional_upland_landscape as DolomiteSurveyHabitat;stream=g.world.regional_stream
	if p==null or not p.loaded or h==null or h.mapped_plateau==null or h.mapped_plateau.buildings.size()!=55 or h.dense_forest==null or int(stream.snapshot().geographic_horizon.get("mesh_count",0))!=32:
		fail("full mapped candidate required");return
	a=g.world.get_node_or_null("CampanileObliqueAnalogue") as DolomiteObliqueAnalogue
	if a==null or a.mesh==null or a.source_triangles!=3904 or a.max_normal_clearance>.2 or a.get_child_count()!=0:
		fail("actual source mesh/clearance/no-collider contract");return
	cam=g.camera
	g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	paused=true
	var site:=a.global_position
	var n:=a.measured_normal
	var side:=Vector3(n.z,0,-n.x).normalized()
	if not await snap("01-cliff-near",site+n*13.+side*2.,site,54.):fail("near");return
	if not await snap("02-cliff-context",site+n*31.+side*6.+Vector3.UP*2.,site,57.):fail("context");return
	var report:Dictionary={"actual_frames":saved,"pairs":rows,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"software_device":RenderingServer.get_video_adapter_name(),"physical_light_units":true,"same_actual_game_source":true,"analogue_visibility_only":true,"geometry_layout_and_pose_same":true,"source_triangles":a.source_triangles,"max_normal_clearance_m":a.max_normal_clearance,"measured_slope_deg":rad_to_deg(acos(a.measured_normal.y)),"no_added_physical_collider":true,"hardware_gpu_proof":false}
	var file:=FileAccess.open(output.path_join("matched-metadata.json"),FileAccess.WRITE)
	if file==null:fail("metadata");return
	file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("DOLOMITE OBLIQUE PROOF ",JSON.stringify(report))
	g.free();await process_frame;RenderingServer.render_loop_enabled=true
	quit(0 if saved==4 else 1)
