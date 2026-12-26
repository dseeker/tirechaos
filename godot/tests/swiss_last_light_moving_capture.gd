extends SceneTree
# Actual Swiss Free Exploration legal placement/release on the same real
# surveyed 0.5m surface. Dedicated camera only, identical optics/pose rule.
# No target/contact/score injection, no post-release tire transform writes.
# Use --fixed-fps 24 and a real Forward+ Vulkan window at 1280x720.
const Runtime=preload("res://scripts/career_runtime.gd")
const Track=preload("res://tests/swiss_last_light_track_camera.gd")
const CAPTURE_FPS:=24
const DEFAULT_FRAMES:=72
const DEFAULT_HEADING_DEG:=95.0
var capture_heading_deg:=DEFAULT_HEADING_DEG
var explicit_start:=Vector2(INF,INF)
var explicit_power:float=-1.0
var road_composition:=false
const TIRE_ID:="suv"
const SURVEY_SHA:="3d054024a6e3a86cd013fb4266f9ae43efd667db4e1226388790f8f7401d7d46"
const SURVEY_PATH:="res://assets/swiss_last_light/survey/swissalti3d_50cm_grid.bin"
const SKY_HELPER:="res://scripts/swiss/swiss_last_light_environment.gd"
const SITES:=[Vector2(3140,1020),Vector2(3150,1090),Vector2(3120,1065),Vector2(3105,1090),Vector2(3125,990)]
var game:Node3D
var world:SwissTerrain
var camera:Camera3D
var camera_attributes:CameraAttributesPhysical
var track:=Track.new()
var output:=""
var source_sha:=""
var frame_count:=DEFAULT_FRAMES
var site_choice:=-1
var candidate:=false
var frames:Array[Dictionary]=[]
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func _site_art_score(q:Vector2,trees:Array[Vector2],rocks:Array[Vector2])->Dictionary:
	# Same authored source positions in both arms. Prefer a legal clear
	# corridor with visible existing tree/rock sites, never add new props.
	var a:=deg_to_rad(capture_heading_deg)
	var dir:=Vector2(sin(a),-cos(a))
	var view:=dir.rotated(deg_to_rad(50.))
	var score:=0.
	var visible_trees:=0;var visible_rocks:=0;var near_corridor:=0
	for distance in [0.,20.,40.]:
		var origin:=q+dir*float(distance)
		var nearby:Array[Dictionary]=[]
		for t in trees:
			var rel:=t-origin;var d:=rel.length()
			if d<90.:nearby.append({"p":t,"dist":d})
		nearby.sort_custom(func(x,y):return x.dist<y.dist)
		for j in mini(nearby.size(),2):
			var rel:Vector2=nearby[j].p-origin
			if rel.length()>3. and rel.normalized().dot(view)>.70:
				visible_trees+=1;score+=2.5
		for r in rocks:
			var rel:=r-origin
			if rel.length()>4. and rel.length()<48. and rel.normalized().dot(view)>.70:
				visible_rocks+=1;score+=.6
	for t:Vector2 in trees+rocks:
		var rel:Vector2=t-q;var ahead:=rel.dot(dir)
		if ahead>=0. and ahead<=47. and absf(rel.cross(dir))<1.6:near_corridor+=1
	score-=near_corridor*5.
	return {"score":score,"potential_tree_views":visible_trees,"potential_rock_views":visible_rocks,"close_path_sites":near_corridor}
func _select_placement()->Dictionary:
	if explicit_start.is_finite():
		var checked:Dictionary=await game.explore_place(explicit_start,TIRE_ID)
		print("LAST LIGHT EXPLICIT SURVEY ROAD PLACEMENT ",JSON.stringify({"site":[explicit_start.x,explicit_start.y],"heading_deg":capture_heading_deg,"accepted":checked.get("ok",false),"reason":checked.get("reason","")}))
		if checked.get("ok",false):return {"site":explicit_start,"index":-1,"art_probe":{"actual_explicit_survey_site":true},"placement":checked}
		return {}
	var trees:Array[Vector2]=[];var rocks:Array[Vector2]=[]
	for k in game.landmarks.tree_sites:
		for site in game.landmarks.tree_sites[k]:
			var p:Vector3=site.p
			if p.x>=3000. and p.x<=3350. and p.z>=880. and p.z<=1250.:trees.append(Vector2(p.x,p.z))
	for k in game.landmarks.forest_fill_sites:
		for site in game.landmarks.forest_fill_sites[k]:
			var p:Vector3=site.p
			if p.x>=3000. and p.x<=3350. and p.z>=880. and p.z<=1250.:trees.append(Vector2(p.x,p.z))
	for k in game.targets.placements:
		for site in game.targets.placements[k]:
			if site.category!="rock":continue
			var p:Vector2=site.position
			if p.x>=3000. and p.x<=3350. and p.y>=880. and p.y<=1250.:rocks.append(p)
	var ranked:Array[Dictionary]=[]
	for i in SITES.size():
		if site_choice>=0 and i!=site_choice:continue
		var art:=_site_art_score(SITES[i],trees,rocks)
		ranked.append({"index":i,"site":SITES[i],"score":art.score,"art_probe":art})
	ranked.sort_custom(func(a,b):return a.score>b.score if not is_equal_approx(a.score,b.score) else a.index<b.index)
	for row in ranked:
		var placement:Dictionary=await game.explore_place(row.site,TIRE_ID)
		print("LAST LIGHT EXPLORE PLACEMENT ",JSON.stringify({"index":row.index,"site":[row.site.x,row.site.y],"art_probe":row.art_probe,"accepted":placement.get("ok",false),"reason":placement.get("reason","")}))
		if placement.get("ok",false):return {"site":row.site,"index":row.index,"art_probe":row.art_probe,"placement":placement}
	return {}

func _visual_dress()->Dictionary:
	if not "last_light_dress" in game:return {}
	var dress:Node3D=game.get("last_light_dress")
	if not is_instance_valid(dress):return {}
	var data:Dictionary=dress.snapshot()
	var visible:=0
	var ids:Array[String]=[]
	for pattern in ["AuthenticFir_*","ActualPineUnderstory_*","LastLightRockScan"]:
		for item in game.find_children(pattern,"MeshInstance3D",true,false):
			var m:=item as MeshInstance3D
			if m==null or m.mesh==null or not m.is_visible_in_tree():continue
			var center:=m.global_transform*m.mesh.get_aabb().get_center()
			if camera.is_position_in_frustum(center):
				visible+=1;ids.append(str(m.name))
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
		if arg.begins_with("--capture-site="):site_choice=clampi(arg.trim_prefix("--capture-site=").to_int(),0,SITES.size()-1)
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
		if arg=="--capture-road-camera-right":track.camera_side=1.0
	if road_composition and not explicit_start.is_finite():printerr("Road composition requires an explicitly verified survey site");quit(2);return
	track.road_composition=road_composition
	candidate="--swiss-last-light-slice" in OS.get_cmdline_user_args()
	var rd:=RenderingServer.get_rendering_device()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=rd.get_device_name() if rd else "none"
	if output.is_empty() or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or driver!="vulkan" or rd==null or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		printerr("Review requires genuine native Forward+ physical renderer");quit(2);return
	if not "--swiss-last-light-surface" in OS.get_cmdline_user_args() or FileAccess.get_sha256(SURVEY_PATH)!=SURVEY_SHA or not ResourceLoader.exists(SKY_HELPER):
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
	if world==null or not world.is_true_scale_swiss() or world.last_light_surface==null or not runtime.exploring() or not runtime.read_only or game.state!="READY":quit(4);return
	game.heading=capture_heading_deg
	var chosen:Dictionary=await _select_placement()
	if chosen.is_empty():printerr("No legal surveyed source placement");quit(5);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	await ticks(4)
	if game.state!="READY" or game.selected_tire_id!=TIRE_ID or game.stage_score!=0 or not game.hit_ids.is_empty() or not is_instance_valid(game.tire) or not world.last_light_surface.contains(chosen.site) or not world.detail_snapshot().get("last_light_source_slice_resident",false):
		printerr("Actual source terrain or legal READY tyre mismatch");quit(5);return
	var shader:String=world.visual_material.shader.resource_path
	if candidate:
		if shader!="res://shaders/swiss_last_light_terrain.gdshader" or not bool(world.visual_material.get_shader_parameter("soil_roughness_is_arm")) or not bool(world.visual_material.get_shader_parameter("rock_roughness_is_arm")) or not is_instance_valid(game.get("last_light_dress")):
			printerr("Candidate scanned terrain/dress unavailable; no fallback capture");quit(6);return
	elif shader=="res://shaders/swiss_last_light_terrain.gdshader" or is_instance_valid(game.get("last_light_dress")):
		printerr("Baseline unexpectedly contains replacement art");quit(6);return
	var lighting:Dictionary=_lighting()
	if candidate and (not lighting.sky.ends_with("hilly_terrain_01_puresky_1k.hdr") or absf(lighting.sun_lux-18671.97)>4.):
		printerr("Candidate physical HDR source unavailable");quit(6);return
	var radius:float=game.radius;var width:float=game.spec.width
	var mass:float=game.tire.mass
	var base_exposure:CameraAttributesPhysical=game.exposure
	var base_ev:=log(base_exposure.exposure_aperture*base_exposure.exposure_aperture*base_exposure.exposure_shutter_speed*100./base_exposure.exposure_sensitivity)/log(2.)
	var helper:Script=load(SKY_HELPER)
	camera_attributes=helper.call("capture_lens",base_exposure,3.2,Track.FOCAL_MM,8.0)
	if camera_attributes==null:quit(6);return
	camera=Camera3D.new();camera.name="LastLightCaptureOnlyCamera";game.add_child(camera)
	camera.attributes=camera_attributes;camera.make_current()
	camera.near=camera_attributes.frustum_near;camera.far=camera_attributes.frustum_far
	camera.fov=camera_attributes.get_fov()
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
	var start_physics_tick:=Engine.get_physics_frames()
	var prior_elapsed:=0.0
	var max_art_visible:=0;var max_art_active:=0
	var contact_frames:=0
	for i in frame_count:
		await process_frame
		if game.state!="RUNNING" or not is_instance_valid(game.tire) or game.tire.freeze or not is_equal_approx(Engine.time_scale,1.0):
			printerr("Actual legal run ended before capture ",i," ",game.state);quit(9);return
		var p:Vector3=game.tire.global_position
		var v:Vector3=game.tire.linear_velocity
		if not p.is_finite() or not v.is_finite() or not world.last_light_surface.contains(Vector2(p.x,p.z)) or not world.detail_snapshot().get("last_light_source_slice_resident",false):
			printerr("Actual run exited verified source tile");quit(9);return
		var sim:float=game.elapsed
		var dt:=maxf(.001,sim-prior_elapsed);prior_elapsed=sim
		var view:Dictionary=track.pose(camera,world,game.tire,radius,width,sim,dt)
		var art:Dictionary=_visual_dress()
		max_art_visible=maxi(max_art_visible,int(art.get("in_camera_frustum_count",0)))
		max_art_active=maxi(max_art_active,int(art.get("full_source_tree_count",0))+int(art.get("full_source_understory_count",0))+int(art.get("rock_replaced_unique",0)))
		var grounded:=false
		for m in game.tire.surface_manifolds:
			if is_instance_valid(m.collider) and m.collider.is_in_group(SwissTerrain.COLLISION_GROUP):grounded=true;break
		if grounded:contact_frames+=1
		var b:Basis=game.tire.global_basis.orthonormalized()
		var vertical_extent:=radius*sqrt(b.x.y*b.x.y+b.y.y*b.y.y)+width*.5*absf(b.z.y)
		var surface_gap:=p.y-vertical_extent-world.height(p.x,p.z)
		await RenderingServer.frame_post_draw
		var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var im:=root.get_texture().get_image()
		var name:="frame%04d.png"%i
		var path:=output.path_join(name)
		if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or im.save_png(path)!=OK or draws<=0 or prims<=0:
			printerr("Invalid actual 720p framebuffer ",i);quit(10);return
		var row:={"name":name,"index":i,"simulation_s":sim,"physics_tick":Engine.get_physics_frames()-start_physics_tick,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(v),"angular_velocity":LabTrace.vec(game.tire.angular_velocity),"basis":[LabTrace.vec(game.tire.global_basis.x),LabTrace.vec(game.tire.global_basis.y),LabTrace.vec(game.tire.global_basis.z)],"speed_mps":v.length(),"path_m":game.path_length,"actual_surface_contact":grounded,"estimated_physical_surface_gap_m":surface_gap,"surface":world.surface_kind(p.x,p.z),"camera":view,"art":art,"score":game.stage_score,"hits":game.hit_ids.keys(),"draws":draws,"primitives":prims,"sha256":FileAccess.get_sha256(path)}
		frames.append(row)
		print("LAST LIGHT ACTUAL FRAME ",i," sim=",sim," speed=",v.length()," draws=",draws," envelope=",view.envelope," art=",art.get("in_camera_frustum_count",0))
		if not view.terrain_clear or not view.envelope.full:failures+=1
	RenderingServer.render_loop_enabled=false
	var final_state:String=game.state
	var doc:={"source_sha":source_sha,"renderer":"forward_plus","driver":driver,"device":device,"software":("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()),"physical_units":true,"capture_fps":CAPTURE_FPS,"width":1280,"height":720,"candidate":candidate,"actual_free_explore_no_record":runtime.exploring() and runtime.read_only,"actual_legal_launch":true,"road_composition":road_composition,"staged_start_site_index":chosen.index,"start_xz_m":[chosen.site.x,chosen.site.y],"art_probe":chosen.art_probe,"start_position":LabTrace.vec(start),"initial_velocity":LabTrace.vec(initial_velocity),"heading_deg":capture_heading_deg,"requested_legal_power_mps":power,"tire_id":TIRE_ID,"mass_kg":mass,"radius_m":radius,"width_m":width,"survey_sha256":FileAccess.get_sha256(SURVEY_PATH),"asset_manifest_sha256":FileAccess.get_sha256("res://assets/swiss_last_light/SOURCES.json"),"actual_source_detail":world.detail_snapshot(),"material_shader":shader,"lighting":lighting,"base_ev100":base_ev,"camera_ev100":log(camera_attributes.exposure_aperture*camera_attributes.exposure_aperture*camera_attributes.exposure_shutter_speed*100./camera_attributes.exposure_sensitivity)/log(2.),"camera_focal_mm":camera_attributes.frustum_focal_length,"camera_aperture":camera_attributes.exposure_aperture,"final_state":final_state,"source_art_active_max":max_art_active,"source_art_in_frustum_max":max_art_visible,"actual_contact_frames":contact_frames,"artificial_motion_blur":false,"frame_interpolation":false,"args":OS.get_cmdline_user_args(),"frames":frames}
	var out:=FileAccess.open(output.path_join("last-light-moving-review.json"),FileAccess.WRITE)
	if out==null:quit(10);return
	out.store_string(JSON.stringify(doc,"\t")+"\n");out.close()
	game.trace.close()
	quit(1 if failures>0 or frames.size()!=frame_count or contact_frames==0 or (candidate and max_art_active<=0) or (not candidate and max_art_active>0) else 0)
