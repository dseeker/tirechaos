extends SceneTree
# Same actual native scene in strict Forward+; one shader boolean toggled.
# No camera, geometry, collision, light, score, or target modification.
var g:Node3D
var cam:Camera3D
var p:DolomiteSurveyTerrain
var h:DolomiteSurveyHabitat
var stream:RegionalTerrainStream
var output:=""
var rows:Array[Dictionary]=[]
var motion_rows:Array[Dictionary]=[]
var motion_saved:=0
var saved:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func fail(reason:String)->void:
	printerr("DOLOMITE STOCHASTIC WALL FAILED ",reason);quit(1)
func materials()->Array[ShaderMaterial]:
	var unique:Dictionary={}
	for node in g.world.find_children("*","MeshInstance3D",true,false):
		var m:=node.material_override as ShaderMaterial
		if m!=null and m.shader!=null and m.shader.resource_path.ends_with("dolomite_survey_directional_wall.gdshader"):unique[m]=true
	var ground:=g.world.ground_material as ShaderMaterial
	if ground!=null and ground.shader!=null and ground.shader.resource_path.ends_with("dolomite_survey_directional_wall.gdshader"):unique[ground]=true
	var out:Array[ShaderMaterial]=[]
	for m in unique:out.append(m as ShaderMaterial)
	return out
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
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->bool:
	g.world.sync_region(eye,Vector3.ZERO)
	h.sync(eye,Vector3.ZERO,true);h.dense_forest.sync_view(eye,g.tire.global_position,true)
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var pose:=cam.global_transform
	var mats:=materials()
	if mats.is_empty():return false
	for m in mats:
		if m.get_shader_parameter("survey_directional_strata")!=true:return false
	var before:=signature()
	var sun:DirectionalLight3D=g.world.find_children("*","DirectionalLight3D",true,false)[0]
	var sun_pose:=sun.global_transform
	var tire_pose:Transform3D=g.tire.global_transform
	var render_counts:Dictionary={}
	for variant in ["baseline","stochastic"]:
		var here:=output.path_join(variant);DirAccess.make_dir_recursive_absolute(here)
		for m in mats:m.set_shader_parameter("survey_stochastic_wall_projection",variant=="stochastic")
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		if before!=signature() or not cam.global_transform.is_equal_approx(pose) or cam.fov!=fov or not sun.global_transform.is_equal_approx(sun_pose) or not g.tire.global_transform.is_equal_approx(tire_pose):
			printerr("material-only geometry/camera/lighting invariance failed ",name);return false
		var img:=root.get_texture().get_image()
		if img==null or img.is_empty():return false
		var status:=img.save_png(here.path_join(name+".png"))
		if status!=OK:return false
		saved+=1
		render_counts[variant]={"draw_calls":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
		print("DOLOMITE WALL NATIVE ",name," ",variant," renderer=",RenderingServer.get_current_rendering_method()," pose=",pose," geometry_sha=",before," pixels=",img.get_width(),"x",img.get_height())
		RenderingServer.render_loop_enabled=false
	for m in mats:m.set_shader_parameter("survey_stochastic_wall_projection",false)
	rows.append({"name":name,"eye":LabTrace.vec(eye),"look":LabTrace.vec(look),"fov":fov,"actual_slope_deg_at_eye":rad_to_deg(acos(clampf(absf(p.normal_at(eye.x,eye.z).y),0.,1.))),"same_actual_geometry_and_layout_sha":before,"materials":mats.size(),"identical_pose":true,"render_counts":render_counts})
	return true
func inspect(name:String,e:Vector2,l:Vector2,hgt:float,look_height:float,fov:float)->bool:
	return await snap(name,Vector3(e.x,p.height(e.x,e.y)+hgt,e.y),Vector3(l.x,p.height(l.x,l.y)+look_height,l.y),fov)
func motion_series()->bool:
	# Same north steep face as the third static pair. Parallel physical
	# camera motion across five deterministic 0.18m positions. Capture
	# successive actual framebuffers, one new frame per movement after
	# identical start-pose warmup. No terrain/physical state movement.
	var bearing:=0.0;var center:=p.radial_site(bearing,p.radius_at(bearing)*.38)
	var dir:=Vector2(sin(bearing),-cos(bearing));var side:=Vector2(-dir.y,dir.x)
	var q:=center-dir*16.+side*9.;var target:=center+dir*70.
	var base_eye:=Vector3(q.x,p.height(q.x,q.y)+8.,q.y)
	var base_look:=Vector3(target.x,p.height(target.x,target.y)+3.,target.y)
	g.world.sync_region(base_eye,Vector3.ZERO);h.sync(base_eye,Vector3.ZERO,true);h.dense_forest.sync_view(base_eye,g.tire.global_position,true)
	var before:=signature();var tire_pose:Transform3D=g.tire.global_transform
	var sun:DirectionalLight3D=g.world.find_children("*","DirectionalLight3D",true,false)[0]
	var sun_pose:=sun.global_transform;var mats:=materials()
	if mats.is_empty():return false
	var poses:Array[Transform3D]=[]
	for variant in ["baseline","stochastic"]:
		var here:=output.path_join("motion").path_join(variant);DirAccess.make_dir_recursive_absolute(here)
		for mat in mats:mat.set_shader_parameter("survey_stochastic_wall_projection",variant=="stochastic")
		cam.global_position=base_eye;cam.look_at(base_look);cam.fov=64.
		RenderingServer.render_loop_enabled=true
		for i in 6:await process_frame;await RenderingServer.frame_post_draw
		var results:Array[Dictionary]=[]
		for i in 5:
			var delta:=Vector3(.18*float(i),0.,0.)
			cam.global_position=base_eye+delta;cam.look_at(base_look+delta)
			if variant=="baseline":poses.append(cam.global_transform)
			elif not cam.global_transform.is_equal_approx(poses[i]):return false
			await process_frame;await RenderingServer.frame_post_draw
			if before!=signature() or not g.tire.global_transform.is_equal_approx(tire_pose) or not sun.global_transform.is_equal_approx(sun_pose) or cam.fov!=64.:return false
			var img:=root.get_texture().get_image()
			if img==null or img.is_empty():return false
			var filename:="north-motion-%02d.png"%i
			if img.save_png(here.path_join(filename))!=OK:return false
			motion_saved+=1
			results.append({"name":filename,"eye":LabTrace.vec(base_eye+delta),"look":LabTrace.vec(base_look+delta),"fov":cam.fov,"draw_calls":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)})
		RenderingServer.render_loop_enabled=false
		motion_rows.append({"variant":variant,"frames":results,"same_actual_geometry_and_layout_sha":before,"identical_pose_sequence":true})
		print("DOLOMITE STOCHASTIC MOTION ",JSON.stringify(motion_rows.back()))
	for mat in mats:mat.set_shader_parameter("survey_stochastic_wall_projection",false)
	return motion_saved==10
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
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
	cam=g.camera
	g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	paused=true
	var tire:Vector3=g.tire.global_position
	var nd:=maxf(2.4,float(g.effective_spec().radius)*3.1)
	var close:=tire+Vector3(-nd*.72,nd*.42,nd*.75)
	close.y=maxf(close.y,p.height(close.x,close.z)+.68)
	if not await snap("01-launch-ground-negative-control",close,tire+Vector3(nd*.36,0.,0.),63.):fail("ground");return
	if not await inspect("02-santner-steep-crown",Vector2(-327,-1480),Vector2(-312,-1460),4.3,.4,63.):fail("Santner");return
	# Same earlier actual north upper and east lower radial camera roles.
	for row in [[0,.38,"03-north-steep-face"],[2,.72,"04-east-intermediate-face"]]:
		var bearing:float=float(row[0])*TAU/8.;var center:=p.radial_site(bearing,p.radius_at(bearing)*float(row[1]));var dir:=Vector2(sin(bearing),-cos(bearing));var side:=Vector2(-dir.y,dir.x)
		if not await inspect(str(row[2]),center-dir*16.+side*9.,center+dir*70.,8.,3.,64.):fail(str(row[2]));return
	# Actual independently selected source escarpment.
	var e:=Vector3(1000.,p.height(1000.,-1900.)+40.,-1900.)
	if not await snap("05-east-escarpment",e,Vector3(-327.,1250.,-1480.),43.):fail("escarpment");return
	if not await motion_series():fail("short matching motion");return
	var report:Dictionary={"actual_frames":saved,"motion_frames":motion_saved,"motion_series":motion_rows,"pairs":rows,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"software_device":RenderingServer.get_video_adapter_name(),"physical_light_units":true,"same_actual_game_source":true,"material_uniform_only":"survey_stochastic_wall_projection","geometry_layout_and_pose_same":true,"hardware_gpu_proof":false}
	var file:=FileAccess.open(output.path_join("matched-metadata.json"),FileAccess.WRITE)
	if file==null:fail("metadata");return
	file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("DOLOMITE STOCHASTIC WALL PROOF ",JSON.stringify(report))
	g.free();await process_frame;RenderingServer.render_loop_enabled=true
	quit(0 if saved==10 and motion_saved==10 else 1)
