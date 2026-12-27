extends SceneTree
# Actual Swiss Free Exploration legal placement/release on the same real
# surveyed 0.5m surface. Dedicated camera only, identical optics/pose rule.
# No target/contact/score injection, no post-release tire transform writes.
# Use --fixed-fps 24 and a real Forward+ Vulkan window at 1280x720.
const Runtime=preload("res://scripts/career_runtime.gd")
const Track=preload("res://tests/swiss_last_light_authentic_suv_track_camera.gd")
const CAPTURE_FPS:=24
const DEFAULT_FRAMES:=72
const DEFAULT_HEADING_DEG:=95.0
var capture_heading_deg:=DEFAULT_HEADING_DEG
var explicit_start:=Vector2(INF,INF)
var explicit_power:float=-1.0
var road_composition:=false
const TIRE_ID:="suv"
const SURVEY_SHA:="2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c"
const SURVEY_PATH:="res://assets/swiss_last_light/road/road_dtm_50cm.bin"
const SKY_HELPER:="res://scripts/swiss/swiss_last_light_environment.gd"
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const MEADOW_MANIFEST_PATH:="res://assets/swiss_last_light_meadow/SOURCES.json"
const DENSE_HERO_PATH:="res://assets/swiss_last_light/fir_tree_01/fir_tree_01_b_full_hash_mesh.res"
const QWANTANI_PATH:="res://assets/skies/qwantani_late_afternoon_puresky_1k.hdr"
var game:Node3D
var world:SwissTerrain
var camera:Camera3D
var camera_attributes:CameraAttributesPhysical
var track:=Track.new()
var output:=""
var source_sha:=""
var frame_count:=DEFAULT_FRAMES
var candidate:=false
var scan_candidate:=false
var frames:Array[Dictionary]=[]
var physical_ticks:Array[Dictionary]=[]
const REVIEW_INDICES:=[8,20,23]
const CONTACT_INDICES:=[8,19,20,22,23]
const FINAL_CONTACT_INDICES:=[19,23,30,35]
var final_contact_capture:=false
var low_cover_capture:=false
var review_indices:Array=REVIEW_INDICES
var settled_pair:=false
var contact_capture:=false
var settle_witnesses:Array[Dictionary]=[]
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func _select_placement()->Dictionary:
	if not explicit_start.is_finite():return {}
	var checked:Dictionary=await game.explore_place(explicit_start,TIRE_ID)
	print("LAST LIGHT EXPLICIT SURVEY ROAD PLACEMENT ",JSON.stringify({"site":[explicit_start.x,explicit_start.y],"heading_deg":capture_heading_deg,"accepted":checked.get("ok",false),"reason":checked.get("reason","")}))
	if checked.get("ok",false):return {"site":explicit_start,"index":-1,"art_probe":{"actual_explicit_survey_site":true},"placement":checked}
	return {}

func _actual_road_offset(q:Vector2)->float:
	return ROAD.distance(q,world.last_light_surface.road_layout).x

func _visual_dress()->Dictionary:
	var profile:Node3D=game.landmarks.road_forest
	if not is_instance_valid(profile):return {}
	var data:Dictionary=profile.snapshot()
	var visible:=0
	var ids:Array[String]=[]
	if is_instance_valid(profile.hero):
		var h:MeshInstance3D=profile.hero
		if h.mesh!=null and h.is_visible_in_tree() and camera.is_position_in_frustum(h.global_transform*h.mesh.get_aabb().get_center()):
			visible+=1;ids.append(str(h.name))
	for n:MultiMeshInstance3D in profile.batches.values():
		if not n.is_visible_in_tree() or n.multimesh==null or n.multimesh.mesh==null:continue
		var center:Vector3=n.multimesh.mesh.get_aabb().get_center()
		for i in n.multimesh.instance_count:
			if camera.is_position_in_frustum(n.global_transform*n.multimesh.get_instance_transform(i)*center):visible+=1
	if is_instance_valid(profile.turf):
		var sample:=0
		for i in range(0,profile.turf.positions.size(),8):
			if camera.is_position_in_frustum(profile.turf.positions[i]+Vector3.UP*.1):sample+=1
		data["source_turf_frustum_sample_count"]=sample
	data["in_camera_frustum_count"]=visible;data["in_camera_frustum_names"]=ids
	return data
func _lighting()->Dictionary:
	var env_node:WorldEnvironment=game.find_children("*","WorldEnvironment",false,false)[0]
	var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",false,false)[0]
	var env:=env_node.environment
	var sky_mat:Material=env.sky.sky_material
	var panorama:Texture2D=sky_mat.get_shader_parameter("panorama") if sky_mat is ShaderMaterial else sky_mat.panorama
	return {"sky":panorama.resource_path,"sky_material":sky_mat.shader.resource_path if sky_mat is ShaderMaterial else "panorama","sky_nits":env.background_intensity,"sun_lux":sun.light_intensity_lux,"sun_temperature_k":sun.light_temperature,"sun_direction":LabTrace.vec(sun.global_basis.z),"fog_density":env.fog_density,"tonemap":env.tonemap_mode,"ambient_energy":env.ambient_light_energy}

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
		if arg.begins_with("--capture-frames="):frame_count=clampi(arg.trim_prefix("--capture-frames=").to_int(),12,120)
		if arg.begins_with("--capture-start="):
			var q:=arg.trim_prefix("--capture-start=").split(",")
			if q.size()!=2 or not q[0].is_valid_float() or not q[1].is_valid_float():quit(2);return
			explicit_start=Vector2(q[0].to_float(),q[1].to_float())
		if arg.begins_with("--capture-heading="):
			var h:=arg.trim_prefix("--capture-heading=")
			if not h.is_valid_float():quit(2);return
			capture_heading_deg=fposmod(h.to_float(),360.)
		if arg.begins_with("--capture-power="):
			var power_arg:=arg.trim_prefix("--capture-power=")
			if not power_arg.is_valid_float():quit(2);return
			explicit_power=power_arg.to_float()
		if arg=="--capture-road-composition":road_composition=true
		if arg=="--capture-settled-pair":settled_pair=true
		if arg=="--capture-ground-contact":contact_capture=true
		if arg=="--capture-ground-final":final_contact_capture=true
		if arg=="--capture-low-source-cover":low_cover_capture=true
		if arg=="--capture-road-camera-right":track.camera_side=1.0
	if contact_capture:
		review_indices=CONTACT_INDICES
		if frame_count<=23:printerr("Contact capture requires through frame 23");quit(2);return
	if final_contact_capture:
		review_indices=FINAL_CONTACT_INDICES
		if frame_count<=35 or not settled_pair:printerr("Actual source contact review requires settled native capture through frame35");quit(2);return
	if low_cover_capture:
		review_indices=[0,5,9,13,19,23]
		if frame_count<=23 or not settled_pair:quit(2);return
	if not road_composition or not explicit_start.is_finite():printerr("Road composition requires an explicitly verified survey site");quit(2);return
	track.road_composition=road_composition
	candidate=ROAD.art()
	scan_candidate="--suv-full-scan-hero" in OS.get_cmdline_user_args()
	if not candidate or not "--swiss-last-light-grazing" in OS.get_cmdline_user_args() or track.camera_side!=1.0:printerr("Both arms require the identical source road/grazing sun and opposite-side review camera");quit(2);return
	var rd:=RenderingServer.get_rendering_device()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=rd.get_device_name() if rd else "none"
	if output.is_empty() or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or driver!="vulkan" or rd==null or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		printerr("Review requires genuine native Forward+ physical renderer");quit(2);return
	if not ROAD.requested() or FileAccess.get_sha256(SURVEY_PATH)!=SURVEY_SHA or not ResourceLoader.exists(SKY_HELPER) or FileAccess.get_sha256(MEADOW_MANIFEST_PATH)!="bd7dd7798a4050ab446f97a9c0fe3eb9656690d20ac42721ef31ff3999178a5d" or FileAccess.get_sha256(DENSE_HERO_PATH)!="ddfe5ad36295641dc1aff9499325668a0f8ededf475ea8dd14848f42043693f5" or FileAccess.get_sha256(QWANTANI_PATH)!="9ac3609a3b1381c1c5f0775abf65835ac4215739b5860c60883cf0b215132dfd":
		printerr("Verified new Swiss source surface and dedicated physical lens helper required");quit(3);return
	if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(3);return
	print("LAST LIGHT REAL DEVICE ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"device":device,"source_sha":source_sha,"software":("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower())}))
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	DesktopVisualQuality.apply_viewport(root,2)
	# Existing public exploration handoff, ephemeral read-only; no unlocks.
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	await ticks(6)
	world=game.world as SwissTerrain
	if world==null or not world.is_true_scale_swiss() or world.last_light_surface==null or not world.last_light_surface.road_mode or not runtime.exploring() or not runtime.read_only or game.state!="READY":quit(4);return
	game.heading=capture_heading_deg
	var chosen:Dictionary=await _select_placement()
	if chosen.is_empty():printerr("No legal surveyed source placement");quit(5);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	await ticks(4)
	if final_contact_capture and (not is_instance_valid(game.source_ground_fx) or not is_instance_valid(game.source_ground_track)):printerr("Actual native source contact FX/tread field unavailable");quit(5);return
	if game.state!="READY" or game.selected_tire_id!=TIRE_ID or game.stage_score!=0 or not game.hit_ids.is_empty() or not is_instance_valid(game.tire) or not world.last_light_surface.contains(chosen.site) or not world.detail_snapshot().get("last_light_source_slice_resident",false):
		printerr("Actual source terrain or legal READY tyre mismatch");quit(5);return
	var shader:String=world.visual_material.shader.resource_path
	var profile:Node3D=game.landmarks.road_forest
	if not is_instance_valid(profile) or int(profile.snapshot().get("source_sites",0))<100 or not bool(profile.snapshot().get("source_forest_ready",false)):
		printerr("Shared verified source forest unavailable");quit(6);return
	var ground_candidate:bool="--swiss-last-light-ground-cover" in OS.get_cmdline_user_args()
	var live_candidate:bool="--swiss-last-light-live-blades" in OS.get_cmdline_user_args()
	if not ground_candidate or not live_candidate:printerr("Exact accepted R2 road and explicit live blade source required");quit(6);return
	# Prewarm cosmetic source cells while legal READY remains frozen, no
	# physical tire motion. Exact cinema optics and camera track unchanged.
	var frozen_ready:Transform3D=game.tire.global_transform
	paused=true
	if ground_candidate:
		if not is_instance_valid(profile.turf):printerr("Requested true source turf unavailable");quit(6);return
		profile.turf.process_mode=Node.PROCESS_MODE_ALWAYS;profile.turf.sync(game.tire.global_position)
		var prewarm_frames:=0
		for k in 3000:
			if profile.turf.settled() and prewarm_frames%2==0:break
			await process_frame;prewarm_frames+=1
		if not profile.turf.settled():printerr("Actual source cell prewarm did not settle");quit(6);return
		if int(profile.turf.snapshot().get("source_photo_blades",0))!=7 or not bool(profile.turf.snapshot().get("authored_curved_source_blades",false)):printerr("Actual R3 photographed blade source not active");quit(6);return
		profile.turf.process_mode=Node.PROCESS_MODE_INHERIT
	else:
		await process_frame;await process_frame
	if game.tire.global_transform!=frozen_ready or game.state!="READY":printerr("Cosmetic prewarm mutated legal READY pose");quit(6);return
	paused=false
	var road_art:Dictionary=profile.snapshot()
	if candidate:
		var expected_shader:="res://shaders/swiss_last_light_road_ground_pbr.gdshader" if ground_candidate else "res://shaders/swiss_last_light_road_terrain.gdshader"
		if shader!=expected_shader or world.visual_material.get_shader_parameter("gravel_arm")==null or world.visual_material.get_shader_parameter("forest_arm")==null or not bool(road_art.get("native_complete_plants",false)) or str(road_art.get("full_dense_fir_hero","")).is_empty():
			printerr("Candidate scanned road terrain/dense forest/complete flora unavailable; no fallback capture");quit(6);return
	elif shader=="res://shaders/swiss_last_light_road_terrain.gdshader" or bool(road_art.get("native_complete_plants",false)) or not str(road_art.get("full_dense_fir_hero","")).is_empty():
		printerr("Baseline unexpectedly contains replacement road art");quit(6);return
	var lighting:Dictionary=_lighting()
	if candidate and (not lighting.sky.ends_with("qwantani_late_afternoon_puresky_1k.hdr") or absf(lighting.sun_lux-49965.085)>4.):
		printerr("Candidate physical HDR source unavailable");quit(6);return
	var radius:float=game.radius;var width:float=game.spec.width
	var mass:float=game.tire.mass
	var render_mesh:MeshInstance3D=game.tire.get_child(1) as MeshInstance3D
	var rubber:ShaderMaterial=game.rubber
	var scan_requested:=CareerTireArt.suv_scan_requested(game.spec)
	if render_mesh==null or render_mesh.mesh==null or rubber==null or render_mesh.material_override!=rubber or scan_requested!=scan_candidate or bool(rubber.get_shader_parameter("suv_full_scan_enabled"))!=scan_candidate:
		printerr("Requested actual native SUV scan shader/mesh mismatch");quit(6);return
	var visual_scan_paths:Array[String]=[]
	if scan_candidate:
		for parameter in ["suv_scan_color","suv_scan_normal","suv_scan_arm"]:
			var tex:Texture2D=rubber.get_shader_parameter(parameter) as Texture2D
			if tex==null or not tex.resource_path.begins_with("res://assets/career_tires/suv_scan/"):quit(6);return
			visual_scan_paths.append(tex.resource_path)
	var shape_node:CollisionShape3D=game.tire.get_child(0) as CollisionShape3D
	var shape:CylinderShape3D=shape_node.shape as CylinderShape3D if shape_node!=null else null
	if shape==null or not is_equal_approx(shape.radius,radius) or not is_equal_approx(shape.height,width):quit(6);return
	var physical_tire:Dictionary={"shape":"CylinderShape3D","radius_m":shape.radius,"width_m":shape.height,"mass_kg":mass,"inertia":LabTrace.vec(game.tire.inertia),"friction":game.tire.physics_material_override.friction,"bounce":game.tire.physics_material_override.bounce}
	var base_exposure:CameraAttributesPhysical=game.exposure
	var en:WorldEnvironment=game.find_children("*","WorldEnvironment",false,false)[0]
	if base_exposure==null or en.camera_attributes!=base_exposure:printerr("Expected source physical environment camera resource");quit(6);return
	var source_authored_ev:=log(base_exposure.exposure_aperture*base_exposure.exposure_aperture*base_exposure.exposure_shutter_speed*100./base_exposure.exposure_sensitivity)/log(2.)
	# Fixed physical forest camera exposure, before any actual framebuffer
	# warmup. Same exact source sky/sun, no added lights/tints/post-grade.
	base_exposure.exposure_aperture=8.0
	base_exposure.exposure_shutter_speed=100.0
	base_exposure.exposure_sensitivity=100.0
	base_exposure.auto_exposure_enabled=false
	var base_ev:=log(base_exposure.exposure_aperture*base_exposure.exposure_aperture*base_exposure.exposure_shutter_speed*100./base_exposure.exposure_sensitivity)/log(2.)
	var helper:Script=load(SKY_HELPER)
	camera_attributes=helper.call("capture_lens",base_exposure,3.2,Track.FOCAL_MM,8.0)
	if camera_attributes==null:quit(6);return
	camera_attributes.auto_exposure_enabled=false
	camera=Camera3D.new();camera.name="LastLightCaptureOnlyCamera";game.add_child(camera)
	camera.attributes=camera_attributes;camera.make_current()
	camera.near=camera_attributes.frustum_near;camera.far=camera_attributes.frustum_far
	camera.fov=camera_attributes.get_fov()
	if root.get_camera_3d()!=camera or not camera.is_current() or camera.attributes!=camera_attributes or camera_attributes.auto_exposure_enabled or not is_equal_approx(camera_attributes.exposure_shutter_speed,100.) or not is_equal_approx(camera_attributes.exposure_sensitivity,100.):
		printerr("Actual viewport fixed physical exposure resource mismatch");quit(6);return
	var direction:=Vector3(sin(deg_to_rad(capture_heading_deg)),0.,-cos(deg_to_rad(capture_heading_deg)))
	track.reset(direction)
	var ready_pose:Transform3D=game.tire.global_transform
	# Only for this review: hide HUD and detach the automatic player
	# camera update, not any physical tick, collision, score or world art.
	for c in game.find_children("*","CanvasLayer",true,false):c.visible=false
	game.set_process(false)
	game.director.set_process(false)
	var initial_camera:Dictionary=track.pose(camera,world,game.tire,radius,width,0.0,1./CAPTURE_FPS)
	if not initial_camera.terrain_clear or not initial_camera.envelope.full:printerr("Initial track framing invalid");quit(7);return
	# Frozen legal READY pose while the actual physical sky cubemap and
	# native framebuffer warm; physical release begins only afterwards.
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 14:
		await process_frame
		await RenderingServer.frame_post_draw
		print("LAST LIGHT WARMUP ",i+1," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if game.tire.global_transform!=ready_pose or game.state!="READY":quit(7);return
	paused=false
	RenderingServer.render_loop_enabled=false
	Engine.time_scale=1.0
	var legal_speeds:=CareerLaunchProfile.speed_range(game.spec)
	var power:float=legal_speeds.y if explicit_power<0. else explicit_power
	if not is_finite(power) or power<legal_speeds.x or power>legal_speeds.y:
		printerr("Requested physical legal power outside allowed tire range");quit(8);return
	# Real public legal launch, including actual Jolt inertia and spin cap.
	if not game.launch(power,capture_heading_deg):printerr("Actual legal Explore launch rejected");quit(8);return
	camera.make_current()
	var start:Vector3=game.tire.global_position
	var initial_velocity:Vector3=game.tire.linear_velocity
	var prior_elapsed:=0.0
	var max_art_visible:=0;var max_art_active:=0
	var contact_frames:=0
	for i in frame_count:
		await process_frame
		if game.state!="RUNNING" or not is_instance_valid(game.tire) or game.tire.freeze or not is_equal_approx(Engine.time_scale,1.0) or root.get_camera_3d()!=camera or camera.attributes!=camera_attributes or camera_attributes.auto_exposure_enabled or not is_equal_approx(camera_attributes.exposure_shutter_speed,100.):
			printerr("Actual legal run ended before capture ",i," ",game.state);quit(9);return
		var p:Vector3=game.tire.global_position
		var v:Vector3=game.tire.linear_velocity
		if not p.is_finite() or not v.is_finite() or not world.last_light_surface.contains(Vector2(p.x,p.z)) or not world.detail_snapshot().get("last_light_source_slice_resident",false):
			printerr("Actual run exited verified source tile");quit(9);return
		var sim:float=game.elapsed
		var dt:=maxf(.001,sim-prior_elapsed);prior_elapsed=sim
		var view:Dictionary=track.pose(camera,world,game.tire,radius,width,sim,dt)
		# Review-only cosmetic readiness barrier; no tire pose, velocity,
		# physics, scoring or camera writes while waiting for the real
		# native source cells to become resident. Both material arms use it.
		if settled_pair and i in review_indices:
			var frozen_pose:Transform3D=game.tire.global_transform
			var frozen_velocity:Vector3=game.tire.linear_velocity
			var frozen_angular:Vector3=game.tire.angular_velocity
			var frozen_tick:int=game.sample_tick
			var frozen_score:int=game.stage_score
			var frozen_elapsed:float=game.elapsed
			paused=true;profile.turf.process_mode=Node.PROCESS_MODE_ALWAYS;profile.turf.sync(p)
			var wait_frames:=0
			for k in 3000:
				if profile.turf.settled():break
				await process_frame;wait_frames+=1
			if not profile.turf.settled() or game.state!="RUNNING" or game.tire.global_transform!=frozen_pose or game.tire.linear_velocity!=frozen_velocity or game.tire.angular_velocity!=frozen_angular or game.sample_tick!=frozen_tick or game.stage_score!=frozen_score or game.elapsed!=frozen_elapsed:
				printerr("Review-only source readiness failed or physical state changed ",i);quit(9);return
			profile.turf.process_mode=Node.PROCESS_MODE_INHERIT
			settle_witnesses.append({"index":i,"actual_physics_tick":frozen_tick,"wait_frames":wait_frames,"actual_body_unchanged":true,"source_settled":true,"source_positions_sha":profile.turf.positions.to_byte_array().hex_encode().sha256_text()})
			paused=false
		var art:Dictionary=_visual_dress()
		max_art_visible=maxi(max_art_visible,int(art.get("in_camera_frustum_count",0)))
		max_art_active=maxi(max_art_active,(0 if str(art.get("full_dense_fir_hero","")).is_empty() else 1)+int(art.get("actual_grass_instances",0))+int(art.get("actual_fern_instances",0))+int(art.get("actual_weed_instances",0)))
		var grounded:=false
		for m in game.tire.surface_manifolds:
			if is_instance_valid(m.collider) and m.collider.is_in_group(SwissTerrain.COLLISION_GROUP):grounded=true;break
		if grounded:contact_frames+=1
		var b:Basis=game.tire.global_basis.orthonormalized()
		var vertical_extent:=radius*sqrt(b.x.y*b.x.y+b.y.y*b.y.y)+width*.5*absf(b.z.y)
		var surface_gap:=p.y-vertical_extent-world.height(p.x,p.z)
		var tick:Dictionary={"index":i,"simulation_s":sim,"physics_tick":game.sample_tick,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(v),"angular_velocity":LabTrace.vec(game.tire.angular_velocity),"basis":[LabTrace.vec(game.tire.global_basis.x),LabTrace.vec(game.tire.global_basis.y),LabTrace.vec(game.tire.global_basis.z)],"speed_mps":v.length(),"path_m":game.path_length,"actual_surface_contact":grounded,"estimated_physical_surface_gap_m":surface_gap,"road_centerline_offset_m":_actual_road_offset(Vector2(p.x,p.z)),"road_half_width_m":ROAD.distance(Vector2(p.x,p.z),world.last_light_surface.road_layout).y,"surface":world.surface_kind(p.x,p.z),"camera":view,"art":art,"score":game.stage_score,"hits":game.hit_ids.keys()}
		if is_instance_valid(game.source_ground_fx):tick["source_ground_contact_fx"]=game.source_ground_fx.snapshot()
		if is_instance_valid(game.source_ground_track):tick["source_ground_track"]=game.source_ground_track.snapshot()
		physical_ticks.append(tick)
		if i in review_indices:
			var same_pose_contact:Dictionary={}
			var same_pose_low_cover:Dictionary={}
			if final_contact_capture:
				# Three actual native framebuffers in the same naturally
				# reached game pose. Only render appearance/track visibility
				# varies: round dust, fine wisps, then fine wisps + real tracks.
				var fixed_pose:Transform3D=game.tire.global_transform
				var fixed_camera:Transform3D=camera.global_transform
				var fixed_focus:float=camera_attributes.frustum_focus_distance
				var fixed_v:Vector3=game.tire.linear_velocity
				var fixed_spin:Vector3=game.tire.angular_velocity
				var fixed_tick:int=game.sample_tick
				var fixed_score:int=game.stage_score
				var fixed_elapsed:float=game.elapsed
				var fixed_source_sha:String=profile.turf.positions.to_byte_array().hex_encode().sha256_text()
				var particle_count:int=game.source_ground_fx.snapshot().live_particles
				var actual_stamps:int=game.source_ground_track.snapshot().stamps
				paused=true;RenderingServer.render_loop_enabled=true
				game.source_ground_track.set_same_pose_review_visible(false)
				if not game.source_ground_fx.set_same_pose_review_legacy(true):quit(10);return
				for k in 2:
					await process_frame;await RenderingServer.frame_post_draw
				var legacy:=root.get_texture().get_image()
				var legacy_path:=output.path_join("frame%04d-legacy.png"%i)
				var legacy_draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var legacy_primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				if legacy==null or legacy.is_empty() or legacy.get_size()!=Vector2i(1280,720) or legacy.save_png(legacy_path)!=OK:quit(10);return
				var legacy_shader:String=game.source_ground_fx.snapshot().actual_particle_shader
				if not game.source_ground_fx.set_same_pose_review_legacy(false):quit(10);return
				for k in 2:
					await process_frame;await RenderingServer.frame_post_draw
				var wisp:=root.get_texture().get_image()
				var wisp_path:=output.path_join("frame%04d-wisp.png"%i)
				var wisp_draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var wisp_primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				if wisp==null or wisp.is_empty() or wisp.get_size()!=Vector2i(1280,720) or wisp.save_png(wisp_path)!=OK:quit(10);return
				var wisp_shader:String=game.source_ground_fx.snapshot().actual_particle_shader
				game.source_ground_track.set_same_pose_review_visible(true)
				for k in 2:
					await process_frame;await RenderingServer.frame_post_draw
				if camera.global_transform!=fixed_camera or camera_attributes.frustum_focus_distance!=fixed_focus or game.tire.global_transform!=fixed_pose or game.tire.linear_velocity!=fixed_v or game.tire.angular_velocity!=fixed_spin or game.sample_tick!=fixed_tick or game.stage_score!=fixed_score or game.elapsed!=fixed_elapsed or profile.turf.positions.to_byte_array().hex_encode().sha256_text()!=fixed_source_sha or game.source_ground_fx.snapshot().live_particles!=particle_count or game.source_ground_track.snapshot().stamps!=actual_stamps:
					printerr("Actual same-pose contact review altered physical state, source seats or contact particles/tracks");quit(10);return
				same_pose_contact={"legacy_name":"frame%04d-legacy.png"%i,"legacy_sha256":FileAccess.get_sha256(legacy_path),"legacy_draws":legacy_draws,"legacy_primitives":legacy_primitives,"legacy_shader":legacy_shader,"wisp_name":"frame%04d-wisp.png"%i,"wisp_sha256":FileAccess.get_sha256(wisp_path),"wisp_draws":wisp_draws,"wisp_primitives":wisp_primitives,"wisp_shader":wisp_shader,"actual_particles":particle_count,"actual_stamps":actual_stamps,"same_body_camera_tick_score":true,"same_source_seats":fixed_source_sha}
				RenderingServer.render_loop_enabled=false;paused=false
			elif low_cover_capture:
				var fixed_pose:Transform3D=game.tire.global_transform
				var fixed_camera:Transform3D=camera.global_transform
				var fixed_focus:float=camera_attributes.frustum_focus_distance
				var fixed_v:Vector3=game.tire.linear_velocity
				var fixed_spin:Vector3=game.tire.angular_velocity
				var fixed_score:int=game.stage_score
				var fixed_tick:int=game.sample_tick
				var fixed_elapsed:float=game.elapsed
				var fixed_source_sha:String=profile.turf.positions.to_byte_array().hex_encode().sha256_text()
				var low:Dictionary=profile.low_cover_snapshot()
				var root_uv:Array=[]
				for row in low.actual_source_roots:
					var v0:Array=row.root;var q:=Vector3(float(v0[0]),float(v0[1]),float(v0[2]))
					if camera.is_position_in_frustum(q+Vector3.UP*.1):
						var screen:=camera.unproject_position(q+Vector3.UP*.1)/Vector2(1280.,720.);root_uv.append([screen.x,screen.y])
				for v0 in low.turf_density.root_samples:
					var q:=Vector3(float(v0[0]),float(v0[1]),float(v0[2]))
					if camera.is_position_in_frustum(q+Vector3.UP*.06):
						var screen:=camera.unproject_position(q+Vector3.UP*.06)/Vector2(1280.,720.);root_uv.append([screen.x,screen.y])
				paused=true;RenderingServer.render_loop_enabled=true
				profile.set_low_cover_review_visible(false)
				for k in 2:
					await process_frame;await RenderingServer.frame_post_draw
				var baseline:=root.get_texture().get_image()
				var baseline_path:=output.path_join("frame%04d-before.png"%i)
				var baseline_draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var baseline_primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				if baseline==null or baseline.is_empty() or baseline.get_size()!=Vector2i(1280,720) or baseline.save_png(baseline_path)!=OK:quit(10);return
				profile.set_low_cover_review_visible(true)
				for k in 2:
					await process_frame;await RenderingServer.frame_post_draw
				if camera.global_transform!=fixed_camera or camera_attributes.frustum_focus_distance!=fixed_focus or game.tire.global_transform!=fixed_pose or game.tire.linear_velocity!=fixed_v or game.tire.angular_velocity!=fixed_spin or game.sample_tick!=fixed_tick or game.stage_score!=fixed_score or game.elapsed!=fixed_elapsed or profile.turf.positions.to_byte_array().hex_encode().sha256_text()!=fixed_source_sha or profile.low_cover_snapshot().actual_source_roots!=low.actual_source_roots:
					printerr("Actual source low cover review physical/source state changed");quit(10);return
				same_pose_low_cover={"before_name":"frame%04d-before.png"%i,"before_sha256":FileAccess.get_sha256(baseline_path),"before_draws":baseline_draws,"before_primitives":baseline_primitives,"same_actual_body_camera":true,"same_source_seats":fixed_source_sha,"extra_root_uv":root_uv,"source":low,"source_bend":game.source_blade_bend.snapshot(true) if game.source_blade_bend!=null else {}}
				RenderingServer.render_loop_enabled=false;paused=false
			else:
				RenderingServer.render_loop_enabled=true
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled=false
			var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var prims:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var im:=root.get_texture().get_image()
			var name:="frame%04d.png"%i;var path:=output.path_join(name)
			if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or im.save_png(path)!=OK or draws<=0 or prims<=0:printerr("Invalid actual sparse framebuffer ",i);quit(10);return
			var frame:Dictionary=tick.duplicate(true);frame["name"]=name;frame["draws"]=draws;frame["primitives"]=prims;frame["sha256"]=FileAccess.get_sha256(path);frame["same_pose_contact"]=same_pose_contact;frame["same_pose_low_cover"]=same_pose_low_cover;frames.append(frame)
			print("LAST LIGHT ACTUAL SPARSE FRAME ",i," sim=",sim," speed=",v.length()," draws=",draws," actual complete camera envelope=",view.envelope.full)

		if not view.terrain_clear or not view.envelope.full:failures+=1
	RenderingServer.render_loop_enabled=false
	var final_state:String=game.state
	# Review witness only: no camera/physics/material mutation. Record the
	# actual rendered source texture bindings from the existing terrain.
	var actual_gravel_textures:Dictionary={}
	if world.visual_material is ShaderMaterial:
		for parameter in ["gravel_color","gravel_normal","gravel_arm","full_gravel_color","full_gravel_normal","full_gravel_arm","full_gravel_height","full_gravel_roughness","full_forest_color","full_grass_color"]:
			var tex:Texture2D=world.visual_material.get_shader_parameter(parameter)
			if tex!=null:actual_gravel_textures[parameter]=tex.resource_path
	var doc:={"source_sha":source_sha,"renderer":"forward_plus","driver":driver,"device":device,"software":("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()),"physical_units":true,"capture_fps":CAPTURE_FPS,"width":1280,"height":720,"candidate":scan_candidate,"road_art_both_arms":candidate,"actual_scan_requested":scan_requested,"actual_scan_enabled":bool(rubber.get_shader_parameter("suv_full_scan_enabled")),"actual_scan_texture_paths":visual_scan_paths,"physical_tire":physical_tire,"actual_free_explore_no_record":runtime.exploring() and runtime.read_only,"actual_legal_launch":true,"road_composition":road_composition,"staged_start_site_index":chosen.index,"start_xz_m":[chosen.site.x,chosen.site.y],"art_probe":chosen.art_probe,"start_position":LabTrace.vec(start),"initial_velocity":LabTrace.vec(initial_velocity),"heading_deg":capture_heading_deg,"requested_legal_power_mps":power,"tire_id":TIRE_ID,"mass_kg":mass,"radius_m":radius,"width_m":width,"survey_sha256":FileAccess.get_sha256(SURVEY_PATH),"asset_manifest_sha256":FileAccess.get_sha256("res://assets/swiss_last_light/SOURCES.json"),"actual_source_detail":world.detail_snapshot(),"actual_road_layout_sha":FileAccess.get_sha256(ROAD.FILE),"meadow_manifest_sha":FileAccess.get_sha256(MEADOW_MANIFEST_PATH),"dense_hero_sha":FileAccess.get_sha256(DENSE_HERO_PATH),"grazing_hdr_sha":FileAccess.get_sha256(QWANTANI_PATH),"shared_source_forest_sites":road_art.get("source_sites",0),"candidate_forest_profile":road_art,"material_shader":shader,"lighting":lighting,"source_authored_ev100":source_authored_ev,"base_ev100":base_ev,"camera_resource_rid":str(camera_attributes.get_rid()),"world_camera_resource_rid":str(base_exposure.get_rid()),"active_camera":str(root.get_camera_3d().name),"camera_auto_exposure":camera_attributes.auto_exposure_enabled,"camera_shutter_denominator":camera_attributes.exposure_shutter_speed,"camera_iso":camera_attributes.exposure_sensitivity,"physical_exposure_normalization_expected":1./(camera_attributes.exposure_aperture*camera_attributes.exposure_aperture*camera_attributes.exposure_shutter_speed*(100./camera_attributes.exposure_sensitivity)*1.2),"camera_ev100":log(camera_attributes.exposure_aperture*camera_attributes.exposure_aperture*camera_attributes.exposure_shutter_speed*100./camera_attributes.exposure_sensitivity)/log(2.),"camera_focal_mm":camera_attributes.frustum_focal_length,"camera_aperture":camera_attributes.exposure_aperture,"final_state":final_state,"source_art_active_max":max_art_active,"source_art_in_frustum_max":max_art_visible,"actual_contact_frames":contact_frames,"artificial_motion_blur":false,"frame_interpolation":false,"args":OS.get_cmdline_user_args(),"frames":frames,"physical_ticks":physical_ticks,"sparse_indices":review_indices,"source_readiness_witnesses":settle_witnesses,"settled_pair":settled_pair,"contact_capture":contact_capture,"final_contact_capture":final_contact_capture,"low_cover_capture":low_cover_capture,"ground_candidate":ground_candidate,"live_blade_candidate":live_candidate,"r2_reference_sha":"8d9a9d7e5b6285e0ec3188c8b392ef1cb0c5bb9d","cinema_reference_sha":"acb006ae0c1d161f3a16e814be1ef422a42652dd","exact_track_camera_sha256":FileAccess.get_sha256("res://tests/swiss_last_light_authentic_suv_track_camera.gd"),"actual_ground_texture_bindings":actual_gravel_textures,"neutral_gravel_requested":"--swiss-last-light-neutral-gravel" in OS.get_cmdline_user_args()}
	var out:=FileAccess.open(output.path_join("last-light-moving-review.json"),FileAccess.WRITE)
	if out==null:quit(10);return
	out.store_string(JSON.stringify(doc,"\t")+"\n");out.close()
	game.trace.close()
	quit(1 if failures>0 or frames.size()!=review_indices.size() or physical_ticks.size()!=frame_count or contact_frames==0 or (candidate and (max_art_active<=0 or max_art_visible<=0)) or (not candidate and max_art_active>0) else 0)
