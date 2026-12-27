extends SceneTree
# Real ordinary game launch, public manual camera selection, no body or
# camera transform mutation, no synthesized score or contacts.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var checks:=0
var output:=""
var stage:=0
var expected:=false
var capture_count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(g:Node3D,label:String)->void:
	if output.is_empty():return
	paused=true
	var pose:Transform3D=g.tire.global_transform
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	var before:=Time.get_ticks_msec()
	for i in 12:await RenderingServer.frame_post_draw
	var ms:=Time.get_ticks_msec()-before
	var image:=root.get_texture().get_image()
	check(image.get_size()==Vector2i(1280,720) and image.save_png(output.path_join(label+".png"))==OK and g.tire.global_transform==pose,"actual matched native capture "+label)
	print("SKY_CAPTURE ",JSON.stringify({"label":label,"camera":LabTrace.vec(g.camera.global_position),"camera_rotation":LabTrace.vec(g.camera.global_rotation),"fov":g.camera.fov,"shot":g.camera.shot,"manual":g.camera.manual,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"state":g.state,"path":g.total_path,"score":g.stage_score,"render":RenderingServer.get_current_rendering_method(),"draw_12_ms":ms}))
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=false;capture_count+=1
func choose_camera(g:Node3D,wanted:int)->void:
	for i in DescentCamera.CYCLE_ORDER.size():
		if g.camera.manual==wanted:break
		g.camera.cycle()
	await ticks(120)
	check(g.camera.manual==wanted,"actual player camera choice "+DescentCamera.LABELS[wanted])
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--sky-stage="):stage=int(arg.trim_prefix("--sky-stage="))
		if arg=="--expect-sky3d":expected=true
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	var g:=load("res://scenes/descent_next_gen.tscn").instantiate() as Node3D
	root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	check(g._career_set_stage(stage,Runtime.Progress.Mode.CAREER),"actual unlocked ordinary career stage "+str(stage))
	g._select_tire(9)
	await ticks(20)
	var world:MountainWorld=g.world
	var envs:=world.find_children("*","WorldEnvironment",true,false)
	var suns:=world.find_children("*","DirectionalLight3D",true,false)
	check(envs.size()==1 and suns.size()==1,"one actual WorldEnvironment and one physical sun")
	if envs.size()!=1 or suns.size()!=1:quit(2);return
	var env:Environment=envs[0].environment
	var sun:DirectionalLight3D=suns[0]
	var dome:=world.get_node_or_null("Sky3DNativeReviewDome")
	var shader_path:="" 
	if env.sky.sky_material is ShaderMaterial:shader_path=env.sky.sky_material.shader.resource_path
	check((dome!=null)==expected and bool(world.get_meta("sky3d_native_review",false))==expected,"actual backend opt-in/platform/missing-add-on selection")
	var cloud_before:=Vector2.ZERO
	if expected and dome!=null:
		check(shader_path=="res://addons/sky_3d/shaders/SkyMaterial.gdshader" and dome.get("sky_material")==env.sky.sky_material,"unmodified upstream renderer actually assigned")
		check(not dome.get("fog_mesh").visible and dome.get("_sun_light_node")==null and dome.get("_moon_light_node")==null,"no duplicate lighting or screen fog")
		check(dome.get_node_or_null("Sky3DAttribution")!=null,"required visible upstream ESO credit")
		cloud_before=env.sky.sky_material.get_shader_parameter("cumulus_position")
	var sun_before:=sun.global_transform
	var exposure:CameraAttributesPhysical=world.exposure
	var light_info:={"sun":LabTrace.vec(sun.global_basis.z),"lux":sun.light_intensity_lux,"temperature":sun.light_temperature,"energy":sun.light_energy,"color":[sun.light_color.r,sun.light_color.g,sun.light_color.b],"softness":sun.light_angular_distance,"shadow":sun.shadow_enabled,"shadow_bias":sun.shadow_bias,"shadow_normal_bias":sun.shadow_normal_bias,"shadow_max":sun.directional_shadow_max_distance,"ambient_energy":env.ambient_light_energy,"ambient_sky":env.ambient_light_sky_contribution,"background_intensity":env.background_intensity,"tonemap_exposure":env.tonemap_exposure,"fog_density":env.fog_density,"volumetric_fog_density":env.volumetric_fog_density,"aperture":exposure.exposure_aperture,"iso":exposure.exposure_sensitivity,"shutter":exposure.exposure_shutter_speed,"terrain_type":world.regional_profile.get_script().resource_path if world.regional_profile else "authored"}
	print("SKY_LIGHT ",JSON.stringify(light_info))
	var origin:Vector3=g.tire.global_position
	check(g.tire.freeze and g.state=="READY","ordinary launch ready on real collision terrain")
	var y:=world.height(origin.x,origin.z)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(origin.x,y+30.,origin.z),Vector3(origin.x,y-30.,origin.z),1);ray.exclude=[g.tire.get_rid()]
	var contact:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not contact.is_empty() and absf(contact.position.y-world.surface_fx_height(origin.x,origin.z))<.25,"actual Jolt support at launch")
	print("SKY_BACKEND ",JSON.stringify({"stage":stage,"shader":shader_path,"expected":expected,"actual":dome!=null,"terrain_contact":LabTrace.vec(contact.position) if not contact.is_empty() else [],"render":RenderingServer.get_current_rendering_method()}))
	# Credit is a required real UI notice. Take matched gameplay frames once
	# it has naturally elapsed; wait the same legal ready simulation ticks.
	await ticks(750)
	if expected and dome!=null:
		var cloud_after:Vector2=env.sky.sky_material.get_shader_parameter("cumulus_position")
		check(cloud_after.distance_to(cloud_before)>.01 and sun.global_transform==sun_before,"upstream cloud motion with fixed original solar direction")
		print("SKY_CLOUD ",JSON.stringify({"before":[cloud_before.x,cloud_before.y],"after":[cloud_after.x,cloud_after.y]}))
	await snap(g,"00-ready")
	if not output.is_empty():
		await choose_camera(g,DescentCamera.Shot.DRONE)
		await snap(g,"01-drone-ready")
		await choose_camera(g,DescentCamera.Shot.FORMATION)
	g.slow_enabled=false
	g.aim_slider.value=0.0
	g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,.85)
	g.launch();await ticks(1)
	check(g.state=="RUNNING" and not g.tire.freeze,"ordinary 85 percent launch")
	var captured:Dictionary={}
	for i in 1200:
		await ticks(1)
		for threshold in [12.,24.]:
			if g.state=="RUNNING" and g.total_path>=threshold and not captured.has(threshold):
				captured[threshold]=true
				await snap(g,"02-roll-%02dm"%int(threshold))
		if captured.size()==2 or g.state!="RUNNING":break
	check(g.total_path>=12. and g.tire.global_position.distance_to(origin)>5.,"actual legal tire displacement")
	check(sun.global_transform==sun_before,"unchanged authored sun orientation through real run")
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(g.career.read_only and save_before==save_after,"actual no career save mutation")
	print("SKY_SUMMARY ",JSON.stringify({"checks":checks,"failures":failures,"captures":capture_count,"path":g.total_path,"speed":g.tire.linear_velocity.length(),"position":LabTrace.vec(g.tire.global_position),"score":g.stage_score,"state":g.state,"save_preserved":save_before==save_after}))
	for child in g.find_children("*","AudioStreamPlayer3D",true,false):child.stop();child.stream=null
	for child in g.find_children("*","AudioStreamPlayer",true,false):child.stop();child.stream=null
	# Release QA-held Environment/CameraAttributes references before actual
	# renderer teardown, not while live game evidence is collected.
	env=null;exposure=null
	g.queue_free()
	for i in 12:await process_frame
	OS.delay_msec(300)
	for i in 6:await process_frame
	if not output.is_empty():
		RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
		RenderingServer.render_loop_enabled=true
		for i in 4:await RenderingServer.frame_post_draw
	quit(1 if failures>0 else 0)
