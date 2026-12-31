extends SceneTree
## Actual native optical review. Fog frames are explicitly camera-only
## inspection; lens comparison uses the unmodified ordinary child launch.
const KEY:=&"irish_clear_distance_fog_review"
const VIEWS:=[
	["near-natural-turf",58.,-20.,.82,75.,-17.],
	["middle-valley",300.,-110.,16.,430.,-160.],
	["far-hills",680.,175.,22.,830.,90.],
	["far-valley",1130.,35.,18.,1230.,15.]
]
var game:Node3D
var world:MountainWorld
var cam:DescentCamera
var output:=""
var source:=""
var arm:=""
var rows:Array[Dictionary]=[]
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,n:String)->void:
	checks+=1;print(("PASS " if v else "FAIL ")+n)
	if not v:failures+=1
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis(b:Basis)->Array:return [vec(b.x),vec(b.y),vec(b.z)]
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func native_render()->void:
	await process_frame
	await RenderingServer.frame_post_draw
func environment_receipt()->Dictionary:
	var e:=cam.get_world_3d().environment
	var s:DirectionalLight3D
	for child in world.get_children():
		if child is DirectionalLight3D:s=child;break
	var a:=world.exposure
	return {"fog_density":e.fog_density,"fog_enabled":e.fog_enabled,"fog_mode":e.fog_mode,"fog_color":[e.fog_light_color.r,e.fog_light_color.g,e.fog_light_color.b],"fog_light_energy":e.fog_light_energy,"fog_aerial_perspective":e.fog_aerial_perspective,"fog_sky_affect":e.fog_sky_affect,"fog_sun_scatter":e.fog_sun_scatter,"volumetric_fog_enabled":e.volumetric_fog_enabled,"volumetric_fog_density":e.volumetric_fog_density,"volumetric_fog_length":e.volumetric_fog_length,"tonemap_mode":e.tonemap_mode,"tonemap_exposure":e.tonemap_exposure,"ambient_energy":e.ambient_light_energy,"ambient_sky":e.ambient_light_sky_contribution,"background_intensity":e.background_intensity,"background_multiplier":e.background_energy_multiplier,"sun_lux":s.light_intensity_lux,"sun_temp":s.light_temperature,"sun_basis":basis(s.global_basis),"sun_angle":s.light_angular_distance,"aperture":a.exposure_aperture,"shutter":a.exposure_shutter_speed,"iso":a.exposure_sensitivity,"exposure_multiplier":a.exposure_multiplier,"auto_exposure":a.auto_exposure_enabled,"afternoon":world.irish_meadow_afternoon_active,"taa":root.use_taa,"msaa":int(root.msaa_3d),"render_scale":root.scaling_3d_scale}
func geometry_receipt()->Dictionary:
	var names:=PackedStringArray()
	for node in world.find_children("*","CollisionObject3D",true,false):names.append(str(world.get_path_to(node)))
	names.sort()
	var source_heights:Array=[]
	for q:Vector2 in [Vector2(0,0),Vector2(58,-20),Vector2(300,-110),Vector2(680,175),Vector2(1130,35)]:
		source_heights.append([q.x,q.y,world.height(q.x,q.y),vec(world.normal_at(q.x,q.y))])
	return {"actual_body_count":names.size(),"actual_body_names_sha256":JSON.stringify(Array(names)).sha256_text(),"terrain_source_heights":source_heights,"tire_pose":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size()}
func terrain_distance(uv:Vector2)->Dictionary:
	# Pixel UV is measured against the actual camera. Near ground gets a
	# true collision ray; far silhouette uses authoritative height-provider
	# intersections, explicitly estimates rather than invented depth pixels.
	var size:=cam.get_viewport().get_visible_rect().size
	var origin:=cam.project_ray_origin(uv*size)
	var direction:=cam.project_ray_normal(uv*size)
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*35.,1)
	query.hit_back_faces=true
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
	var near:float=-1.
	if not hit.is_empty() and absf(float(hit.position.y)-world.height(hit.position.x,hit.position.z))<.4:
		near=origin.distance_to(hit.position)
	var dist:=.20;var prev:=0.;var found:float=-1.
	while dist<=1800.:
		var p:=origin+direction*dist
		if world.outside_map(p):break
		if p.y<=world.height(p.x,p.z):
			var lo:=prev;var hi:=dist
			for i in 12:
				var mid:=lerpf(lo,hi,.5);var q:=origin+direction*mid
				if q.y>world.height(q.x,q.z):lo=mid
				else:hi=mid
			found=(lo+hi)*.5;break
		prev=dist
		dist+=1. if dist<40. else (4. if dist<250. else 12.)
	return {"uv":[uv.x,uv.y],"near_actual_collider_distance_m":near,"estimated_terrain_source_distance_m":found}
func distance_grid()->Array:
	var result:Array=[]
	for j in 17:
		for i in 31:
			var uv:=Vector2((i+.5)/31.,(j+.5)/17.)
			result.append(terrain_distance(uv))
	return result
func capture(name:String,inspection:bool,tick:int=-1)->bool:
	var im:=root.get_texture().get_image()
	if im==null or im.get_width()!=1280 or im.get_height()!=720:return false
	var path:=output.path_join(name+".png")
	if im.save_png(path)!=OK:return false
	var row:Dictionary={"name":name,"inspection_only":inspection,"file":path.get_file(),"sha256":FileAccess.get_sha256(path),"tick":tick,"camera":vec(cam.global_position),"basis":basis(cam.global_basis),"fov":cam.fov,"lens":cam.lens.snapshot(),"lens_fx":game.lens_fx.snapshot(),"environment":environment_receipt(),"geometry":geometry_receipt(),"tire_velocity":vec(game.tire.linear_velocity),"tire_basis":basis(game.tire.global_basis),"actual_state":game.state}
	if inspection:row["distance_grid"]=distance_grid()
	rows.append(row)
	return true
func run()->void:
	output=arg("--capture-dir=");source=arg("--source-sha=");arm=arg("--optics-arm=")
	check(output!="" and source.length()==40 and arm in ["fog-stock","fog-positive","fog-negative","lens-on","lens-off"],"exact one optical arm and source")
	check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ viewport")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://descent_scores.cfg"),"disposable ordinary profile")
	check(not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review") and not ExperimentalFeatures.runtime_requested(&"irish_meadow_afternoon_review"),"legacy clock and cloudy sky unchanged")
	check(ExperimentalFeatures.runtime_requested(KEY)==(arm=="fog-positive"),"actual optional haze state")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	check(is_instance_valid(world) and world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain and game.biome==0 and game.state=="READY" and game.tire.freeze and game.stage_score==0,"actual clean Irish career READY")
	check(game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"ordinary default child/aim/power")
	check(is_equal_approx(cam.get_world_3d().environment.fog_density,.00020 if arm=="fog-positive" else .00027),"actual authored fog density")
	check(game.lens_effects_enabled==(arm=="lens-on"),"existing explicit lens control arm")
	if failures>0:quit(2);return
	var before:Vector3=game.tire.global_position
	if arm.begins_with("fog-"):
		game.set_process(false);game.set_physics_process(false)
		cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		for v in VIEWS:
			var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
			var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
			check(not world.outside_map(eye) and not world.outside_map(focus) and eye.y-world.height(eye.x,eye.z)>.35,"actual matched inspection pose "+str(v[0]))
			cam.global_position=eye;cam.look_at(focus);cam.fov=65.
			world.sync_region(anchor)
			if is_instance_valid(world.regional_upland_landscape):
				world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
				if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
				if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
			await frames(8)
			RenderingServer.render_loop_enabled=true
			for j in 3:await native_render()
			check(await capture(str(v[0]),true),"actual matched inspection raster "+str(v[0]))
			RenderingServer.render_loop_enabled=false
		check(before==game.tire.global_position and game.stage_score==0 and game.career_hits.hits.is_empty(),"no tire/score injection or movement in fixed inspection")
	else:
		RenderingServer.render_loop_enabled=true
		await native_render()
		var e:=InputEventKey.new();e.pressed=true;e.keycode=KEY_SPACE;e.echo=false
		game.call("_unhandled_input",e)
		check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.12,"actual legal original Space release")
		var start:=Engine.get_physics_frames()
		while Engine.get_physics_frames()-start<48:await native_render()
		var tick:=Engine.get_physics_frames()-start
		check(tick==48 and cam.skate.active and cam.shot==DescentCamera.Shot.SKATE and not game.impact_cinematic.active and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual identical pre-impact Skate tick48")
		check(game.lens_fx.snapshot().visible==(arm=="lens-on"),"actual existing post-tonemap lens pass visibility")
		check(await capture("actual-skate-preimpact",false,tick),"actual native pre-impact lens control raster")
	var f:=FileAccess.open(output.path_join("optics.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"source":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"checks":checks,"failures":failures,"rows":rows,"flags":OS.get_cmdline_user_args(),"source_only_review":true}, "  "));f.close()
	game.trace.close()
	print("V4_OPTICS_ACTUAL_REVIEW_RESULT ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
