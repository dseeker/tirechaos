extends SceneTree
## Genuine actual geographic skyline same-camera pairs. Both sides use
## identical current terrain, lighting, fog, camera and physical state;
## original apron stays visible; only the real new farther meshes toggle.
var g:Node3D
var cam:Camera3D
var stream:Node3D
var horizon_nodes:Array[MeshInstance3D]=[]
var mapped_material:ShaderMaterial
var compare_landcover:=false
var output:String
var selected:Array[String]=[]
var failures:=0;var saved:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func show_horizon(on:bool)->void:
	for n in horizon_nodes:n.visible=on
func pair(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	if not selected.is_empty() and not name.substr(0,2) in selected:return
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var h=g.world.regional_upland_landscape
	if h!=null and is_instance_valid(h.get("dense_forest")):h.dense_forest.sync_view(eye,g.tire.global_position,true)
	for mode in (["inferred","worldcover"] if compare_landcover else ["baseline","geography"]):
		var here:=output.path_join(mode);DirAccess.make_dir_recursive_absolute(here)
		show_horizon(compare_landcover or mode=="geography")
		if compare_landcover:mapped_material.set_shader_parameter("has_landcover",mode=="worldcover")
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image();var status:=img.save_png(here.path_join(name+".png"))
		saved+=int(status==OK);failures+=int(status!=OK)
		print("GEOGRAPHIC HORIZON NATIVE ",mode," ",name," status=",status," renderer=",RenderingServer.get_current_rendering_method()," eye=",eye," look=",look," fov=",cam.fov," camera_far=",cam.far," fog=",g.world.env.fog_density," rendered_exterior_count=",horizon_nodes.size() if compare_landcover or mode=="geography" else 0," mapped_landcover=",compare_landcover and mode=="worldcover")
		RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--compare-landcover":compare_landcover=true
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--views="):
			for v in arg.trim_prefix("--views=").split(","):selected.append(v)
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	# Only eligibility setup, no physical motion or fabricated score.
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=10000
	if not g._career_set_stage(2,0):quit(3);return
	await ticks(5)
	stream=g.world.regional_stream;cam=g.camera
	if stream==null or cam==null:quit(4);return
	for c in stream.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("GeographicHorizon"):horizon_nodes.append(c)
	if compare_landcover:
		for n in horizon_nodes:
			var m:=n.material_override as ShaderMaterial
			if m!=null and m.shader!=null and m.shader.resource_path.ends_with("dolomite_geographic_horizon.gdshader"):
				mapped_material=m;break
		if mapped_material==null or mapped_material.get_shader_parameter("has_landcover")!=true:
			printerr("Actual source geography palette not loaded");quit(6);return
	if horizon_nodes.size()!=32 or cam.far<64000.0:
		printerr("Geographic horizon not loaded or actual camera clipped: ",horizon_nodes.size()," far=",cam.far);quit(5);return
	g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);stream.set_process(false);cam.make_current();hide_canvas(root)
	# Exact current ready camera state; pose unchanged between paired frames.
	var ready:=cam.global_transform;var ready_fov:=cam.fov
	await pair("01-actual-ready-horizon",ready.origin,ready.origin-ready.basis.z*10.0,ready_fov)
	# Genuine summit panorama in all 8 bearings, same eye position and
	# lens; no screenshot-specific geometry, sky or texture swaps.
	var p=g.world.regional_profile
	var eye:=Vector3(-12.0,p.height(-12,0)+5.0,0.0)
	for i in 8:
		var angle:=float(i)*TAU/8.0;var dir:=Vector3(sin(angle),-.035,-cos(angle)).normalized()
		await pair("%02d-summit-bearing-%03d"%[i+2,i*45],eye,eye+dir*1000.0,55.0)
	# Previously established exact approximate external panorama view.
	var e:=Vector3(3039.0,p.height(3039,-3422)+5.0,-3422.0)
	await pair("10-seiser-alm-approx-external",e,Vector3(-110,1340,-720),20.0)
	show_horizon(true);
	if compare_landcover:mapped_material.set_shader_parameter("has_landcover",true)
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
	print("GEOGRAPHIC_HORIZON_NATIVE ",saved," images failures=",failures);quit(failures)
