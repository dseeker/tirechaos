extends SceneTree
# Diagnostic only: genuine legal free-explore release on the same new actual
# Swiss surveyed road/art. Two actual moving poses, each frozen ONLY for
# native framebuffer A/B. No tire teleport, force injection, or camera change.
const Runtime=preload("res://scripts/career_runtime.gd")
const Track=preload("res://tests/swiss_last_light_track_camera.gd")
const First=preload("res://scripts/swiss/swiss_last_light_environment.gd")
const Grazing=preload("res://scripts/swiss/swiss_last_light_grazing_environment.gd")
const START:=Vector2(3618.6,893.0)
const HEADING:=313.3
const TIRE_ID:="suv"
const CAPTURE_FPS:=24
const PAIR_FRAMES:=[8,23]
const SURVEY_PATH:="res://assets/swiss_last_light/road/road_dtm_50cm.bin"
const SURVEY_SHA:="2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c"
const LAYOUT_PATH:="res://assets/swiss_last_light/road/road_source_layout.json"
const LAYOUT_SHA:="0fb41610bbcd2ee24f82c51ad37e43a17d74c792879b3e142d4c87ce876ff4bb"
var game:Node3D
var world:SwissTerrain
var camera:Camera3D
var lens:CameraAttributesPhysical
var env:WorldEnvironment
var sun:DirectionalLight3D
var track:=Track.new()
var out:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var captured:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func fail(msg:String)->void:
	printerr("SWISS ACTUAL LIGHTING PAIR FAILED ",msg);quit(1)
func art()->Dictionary:
	var dress:Node3D=game.landmarks.get("road_forest")
	if not is_instance_valid(dress):return {}
	var d:Dictionary=dress.snapshot()
	var visible:=0
	for pattern in ["ActualPolyHavenFullDenseFirB","ActualPolyHavenFullYoungFirC","LastLightRoadRockScan"]:
		for item in game.find_children(pattern,"MeshInstance3D",true,false):
			var m:=item as MeshInstance3D
			if m!=null and m.mesh!=null and m.is_visible_in_tree() and camera.is_position_in_frustum(m.global_transform*m.mesh.get_aabb().get_center()):visible+=1
	d["in_camera_frustum_count"]=visible
	return d
func signature()->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	for item in game.find_children("*","MeshInstance3D",true,false):
		var m:=item as MeshInstance3D
		if m==null or m.mesh==null:continue
		ctx.update(var_to_bytes([m.get_instance_id(),m.mesh.get_instance_id(),m.material_override.get_instance_id() if m.material_override else 0,m.global_transform,m.visible]))
	for item in game.find_children("*","MultiMeshInstance3D",true,false):
		var m:=item as MultiMeshInstance3D
		if m==null or m.multimesh==null:continue
		ctx.update(var_to_bytes([m.get_instance_id(),m.multimesh.get_instance_id(),m.multimesh.instance_count,m.global_transform,m.visible]));ctx.update(m.multimesh.buffer.to_byte_array())
	for item in game.find_children("*","CollisionShape3D",true,false):
		var c:=item as CollisionShape3D
		if c==null or c.shape==null:continue
		ctx.update(var_to_bytes([c.get_instance_id(),c.shape.get_instance_id(),c.global_transform,c.disabled]))
		# Actual terrain collider data, not merely node count.
		if c.shape is HeightMapShape3D:ctx.update((c.shape as HeightMapShape3D).map_data.to_byte_array())
		elif c.shape is ConcavePolygonShape3D:ctx.update((c.shape as ConcavePolygonShape3D).get_faces().to_byte_array())
	return ctx.finish().hex_encode()
func physical_ray()->Dictionary:
	var p:Vector3=game.tire.global_position
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*15.,p-Vector3.UP*15.,1)
	var exclude:Array[RID]=[game.tire.get_rid()]
	q.exclude=exclude
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return {}
	return {"pos":LabTrace.vec(hit.position),"normal":LabTrace.vec(hit.normal),"rid":str(hit.rid),"terrain":hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP)}
func lighting()->Dictionary:
	var e:=env.environment
	var m:=e.sky.sky_material as ShaderMaterial
	var photo:Texture2D=m.get_shader_parameter("panorama") if m else null
	return {"sky":photo.resource_path if photo else "missing","sun_direction":LabTrace.vec(sun.global_basis.z),"sun_lux":sun.light_intensity_lux,"temperature_k":sun.light_temperature,"fog_density":e.fog_density,"sky_nits":e.background_intensity,"ambient_energy":e.ambient_light_energy,"exposure_ev100":log(lens.exposure_aperture*lens.exposure_aperture*lens.exposure_shutter_speed*100./lens.exposure_sensitivity)/log(2.)}
func pair(i:int,view:Dictionary)->bool:
	paused=true
	var pose:Transform3D=game.tire.global_transform
	var velocity:Vector3=game.tire.linear_velocity
	var angular:Vector3=game.tire.angular_velocity
	var camera_pose:Transform3D=camera.global_transform
	var camera_fov:=camera.fov;var focus:=lens.frustum_focus_distance
	var elapsed:float=game.elapsed;var path:float=game.path_length;var score:int=game.stage_score;var hits:Array=game.hit_ids.keys()
	var sig:=signature();var ray:=physical_ray()
	if ray.is_empty():printerr("Actual physical support ray absent ",i);return false
	var source_art:=art()
	if not source_art.get("source_forest_ready",false) or not source_art.get("native_complete_plants",false) or int(source_art.get("source_sites",0))<=0 or int(source_art.get("source_tree_triangles",0))<=0 or str(source_art.get("full_dense_fir_hero","")).is_empty() or str(source_art.get("full_young_source_fir","")).is_empty() or int(source_art.get("actual_grass_instances",0))<=0:
		printerr("Actual new source art unavailable ",source_art);return false
	var lights:Dictionary={}
	for variant in ["first","grazing"]:
		var applied:bool=First.apply(env,sun,game.exposure,72.0) if variant=="first" else Grazing.apply(env,sun,game.exposure,72.0)
		if not applied:return false
		RenderingServer.render_loop_enabled=true
		# Actual static native sky radiance mipmap warmup, no physics movement.
		for j in 10:
			await process_frame
			await RenderingServer.frame_post_draw
		var draw_count:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var primitive_count:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if game.tire.global_transform!=pose or game.tire.linear_velocity!=velocity or game.tire.angular_velocity!=angular or game.elapsed!=elapsed or game.path_length!=path or game.stage_score!=score or game.hit_ids.keys()!=hits or camera.global_transform!=camera_pose or camera.fov!=camera_fov or lens.frustum_focus_distance!=focus or signature()!=sig or physical_ray()!=ray:
			printerr("Same physical body/geometry/camera invariance failed ",i," ",variant);return false
		var im:=root.get_texture().get_image()
		var name:="%s-frame%04d.png"%[variant,i]
		if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or im.save_png(out.path_join(name))!=OK or draw_count<=0 or primitive_count<=0:return false
		lights[variant]=lighting();lights[variant]["draws"]=draw_count;lights[variant]["primitives"]=primitive_count
		captured+=1;RenderingServer.render_loop_enabled=false
		print("SWISS LIGHTING ACTUAL PAIR frame=",i," ",variant," pose=",pose," collider_sha=",sig," light=",lights[variant])
	rows.append({"frame":i,"simulation_s":elapsed,"path_m":path,"tire":LabTrace.vec(pose.origin),"velocity":LabTrace.vec(velocity),"angular":LabTrace.vec(angular),"camera":view,"camera_fov":camera_fov,"geometry_sha":sig,"physical_support_ray":ray,"source_art":source_art,"score":score,"hits":hits,"same_pose_geometry_physics":true,"lighting":lights})
	# Restore old environment before next genuine running frame; no body writes.
	if not First.apply(env,sun,game.exposure,72.0):return false
	paused=false
	return true

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
	if out.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		fail("strict actual native physical Forward+ Vulkan");return
	if not "--swiss-last-light-road-art" in OS.get_cmdline_user_args() or not "--swiss-last-light-road-shared" in OS.get_cmdline_user_args() or FileAccess.get_sha256(SURVEY_PATH)!=SURVEY_SHA or FileAccess.get_sha256(LAYOUT_PATH)!=LAYOUT_SHA:
		fail("Both lighting variants must use same actual new source art");return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	DesktopVisualQuality.apply_viewport(root,2)
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game);await ticks(6)
	world=game.world as SwissTerrain
	if world==null or not world.is_true_scale_swiss() or world.last_light_surface==null or not runtime.exploring() or not runtime.read_only or game.state!="READY":
		fail("actual source world and read-only public exploration");return
	game.heading=HEADING
	var placed:Dictionary=await game.explore_place(START,TIRE_ID)
	if not placed.get("ok",false):fail("actual legal road placement "+str(placed));return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	await ticks(4)
	if game.state!="READY" or game.selected_tire_id!=TIRE_ID or game.stage_score!=0 or not game.hit_ids.is_empty() or not world.last_light_surface.contains(START) or not world.detail_snapshot().get("last_light_source_slice_resident",false):
		fail("actual surveyed source READY");return
	if not is_instance_valid(game.landmarks.get("road_forest")) or not world.last_light_surface.road_mode or world.visual_material.shader.resource_path!="res://shaders/swiss_last_light_road_terrain.gdshader":
		fail("new source art absent");return
	env=game.find_children("*","WorldEnvironment",false,false)[0] as WorldEnvironment
	sun=game.find_children("*","DirectionalLight3D",false,false)[0] as DirectionalLight3D
	if not First.apply(env,sun,game.exposure,72.0):fail("first physical source");return
	var radius:float=game.radius;var width:float=game.spec.width
	lens=First.capture_lens(game.exposure,3.2,Track.FOCAL_MM,8.0)
	camera=Camera3D.new();camera.name="LastLightLightingOnlyReviewCamera";game.add_child(camera)
	camera.attributes=lens;camera.make_current()
	camera.near=lens.frustum_near;camera.far=lens.frustum_far;camera.fov=lens.get_fov()
	var direction:=Vector3(sin(deg_to_rad(HEADING)),0.,-cos(deg_to_rad(HEADING)))
	track.road_composition=true;track.camera_side=-1.0
	track.reset(direction)
	for c in game.find_children("*","CanvasLayer",true,false):c.visible=false
	game.set_process(false);game.director.set_process(false)
	var initial:Dictionary=track.pose(camera,world,game.tire,radius,width,0.0,1./CAPTURE_FPS)
	if not initial.terrain_clear or not initial.envelope.full:fail("initial actual camera framing");return
	var ready:Transform3D=game.tire.global_transform;paused=true
	RenderingServer.render_loop_enabled=true
	for j in 10:await process_frame;await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false
	if game.tire.global_transform!=ready or game.state!="READY":fail("legal READY warmup invariant");return
	paused=false
	Engine.time_scale=1.0
	var power:float=CareerLaunchProfile.speed_range(game.spec).y
	if not game.launch(power,HEADING):fail("actual legal Explore launch");return
	camera.make_current()
	var start:Vector3=game.tire.global_position
	var initial_velocity:Vector3=game.tire.linear_velocity
	var prior:=0.0
	for i in range(PAIR_FRAMES[-1]+1):
		await process_frame
		if game.state!="RUNNING" or game.tire.freeze or not is_equal_approx(Engine.time_scale,1.0) or not world.last_light_surface.contains(Vector2(game.tire.global_position.x,game.tire.global_position.z)):
			fail("actual legal run ended "+str(i));return
		var sim:float=game.elapsed
		var view:Dictionary=track.pose(camera,world,game.tire,radius,width,sim,maxf(.001,sim-prior));prior=sim
		if PAIR_FRAMES.has(i):
			if not view.terrain_clear or not view.envelope.full:fail("actual matched camera framing "+str(i));return
			if not await pair(i,view):fail("actual matched pose "+str(i));return
	var report:Dictionary={"first_profile_reoriented_to_same_72deg_for_physical_road_horizon":true,"source_sha":source_sha,"renderer":"forward_plus","driver":"vulkan","adapter":RenderingServer.get_video_adapter_name(),"physical_units":true,"hardware_gpu_proof":false,"actual_source_art_both_arms":true,"actual_legal_launch":true,"actual_free_explore_no_record":true,"start_xz_m":[START.x,START.y],"heading_deg":HEADING,"initial_position":LabTrace.vec(start),"initial_velocity":LabTrace.vec(initial_velocity),"tire_id":TIRE_ID,"legal_power_mps":power,"survey_sha256":FileAccess.get_sha256(SURVEY_PATH),"road_layout_sha256":FileAccess.get_sha256(LAYOUT_PATH),"asset_manifest_sha256":FileAccess.get_sha256("res://assets/swiss_last_light/SOURCES.json"),"same_new_art_shader":world.visual_material.shader.resource_path,"source_detail":world.detail_snapshot(),"actual_framebuffers":captured,"pairs":rows,"actual_no_tire_transform_writes":true,"artificial_motion_blur":false,"actual_game_source":true}
	var file:=FileAccess.open(out.path_join("lighting-only-matched.json"),FileAccess.WRITE);file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("SWISS LIGHTING MATCHED PROOF ",JSON.stringify(report))
	game.trace.close()
	quit(0 if captured==4 else 1)
