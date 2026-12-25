extends SceneTree
## Actual one-pose renderer proof, not GPU speed or hardware acceptance.
## Original desktop project settings stay intact; no effect/collision edits.
var output:="/tmp/highland-forward-plus-software.png"
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-path="):output=a.trim_prefix("--capture-path=")
	var rd:RenderingDevice=RenderingServer.get_rendering_device()
	var method:=RenderingServer.get_current_rendering_method()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var physical:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
	var project_taa:=bool(ProjectSettings.get_setting("rendering/anti_aliasing/quality/use_taa",false))
	print("FORWARD SOFTWARE DEVICE ",JSON.stringify({"method":method,"driver":driver,"device":rd.get_device_name() if rd else "none","vendor":rd.get_device_vendor_name() if rd else "none","project_physical":physical,"project_taa":project_taa,"display":DisplayServer.get_name()}))
	if rd==null or method!="forward_plus" or driver!="vulkan" or not physical or not project_taa or DisplayServer.get_name()=="headless":quit(2);return
	RenderingServer.render_loop_enabled=false
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2 # visual-only prior eligibility
	if not g._career_set_stage(1,CareerProgress.Mode.PRACTICE):quit(3);return
	for i in 3:await physics_frame
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var p:RegionalTerrainScale=g.world.regional_profile
	var q:=Vector2(1016,-650);var eye:=Vector3(q.x,p.height(q.x,q.y)+14,q.y)
	g.world.sync_region(eye,Vector3.ZERO);g.camera.global_position=eye;g.camera.look_at(eye+Vector3(38,-10,-23));g.camera.fov=65.0
	var ground:ShaderMaterial=g.world.ground_material
	var field_bound:bool=ground.get_shader_parameter("use_highland_light_field")
	print("FORWARD SOFTWARE REAL STAGE ",JSON.stringify({"world_profile":p.dimensions().length(),"terrain_shader":ground.shader.resource_path,"field_bound":field_bound,"physical_exposure":g.world.exposure.exposure_aperture,"taa_actual":root.use_taa,"msaa_actual":root.msaa_3d,"fog_enabled":g.world.env.fog_enabled,"volumetric_fog":g.world.env.volumetric_fog_enabled,"ssao":g.world.env.ssao_enabled,"ssil":g.world.env.ssil_enabled,"camera":LabTrace.vec(g.camera.global_position),"near":g.camera.near,"far":g.camera.far}))
	var field_requested:bool="--highland-light-normal-field" in OS.get_cmdline_user_args()
	if field_bound!=field_requested or not root.use_taa:quit(4);return
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame;await RenderingServer.frame_post_draw
		print("FORWARD SOFTWARE FRAME ",i," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var im:=root.get_texture().get_image();var status:=im.save_png(output)
	print("FORWARD SOFTWARE CAPTURE ",output," result=",status," size=",im.get_size()," renderer=",RenderingServer.get_current_rendering_method()," driver=",RenderingServer.get_current_rendering_driver_name())
	RenderingServer.render_loop_enabled=false
	quit(0 if status==OK else 1)
