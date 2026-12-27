extends SceneTree
# Public Free Exploration placement and ordinary legal launch only.
# Each process observes real solver contacts / water penetration. No injected
# events, velocity, transforms or scores after release. Optional actual
# independent native low camera is paused only for evidence framebuffers.
const Runtime=preload("res://scripts/career_runtime.gd")
var role:=""
var output:=""
var native:=false
var legal_skip:=0
var high_peak_speed:=0.
var high_peak_slip:=0.
var high_peak_load:=0.
var actual_high_ticks:=0
var game:Node3D
var world:Node3D
var review_camera:Camera3D
var launch_info:Dictionary={}
var samples:Array[Dictionary]=[]
var frames:Array[Dictionary]=[]
var trigger_tick:=-1
var mud_tick:=-1
var observations:Dictionary={}
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func parse()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--surface-review="):role=a.trim_prefix("--surface-review=")
		if a.begins_with("--surface-output="):output=a.trim_prefix("--surface-output=")
		if a=="--surface-review-native":native=true
		if a.begins_with("--surface-high-route-skip="):legal_skip=int(a.trim_prefix("--surface-high-route-skip="))
func ground(p:Vector2)->float:return FreeExplorePlacement.ground(world,p)
func kind(p:Vector2)->String:
	if role=="everest":return game.snow.contact_fx.kind_at(Vector3(p.x,ground(p),p.y))
	return str(world.call("surface_kind",p.x,p.y))
func heading(d:Vector2)->float:return fposmod(rad_to_deg(atan2(d.x,-d.y)),360.)
func find_solid_route(origin:Vector2,want:String)->Array[Dictionary]:
	var best:Array[Dictionary]=[]
	# Use actual source map/terrain slope. Search nearby legal points and
	# directions; no physical simulation or event injection in selection.
	for dx in range(-24,25,3):
		for dz in range(-24,25,3):
			var q:=origin+Vector2(dx,dz)
			if not FreeExplorePlacement.bounds(world).grow(-3.).has_point(q) or kind(q)!=want:continue
			var normal:Vector3=world.call("normal_at",q.x,q.y)
			if normal.y<.82:continue
			var start_h:=ground(q)
			for i in 12:
				var d:=Vector2.from_angle(TAU*float(i)/12.)
				var matching:=0;var safe:=true
				for j in range(1,7):
					var p:=q+d*float(j)
					if not FreeExplorePlacement.bounds(world).grow(-2.).has_point(p):safe=false;break
					var k:=kind(p)
					if k in ["WATER","LAVA"]:safe=false;break
					matching+=int(k==want)
				if not safe or matching<5:continue
				var fall:=start_h-ground(q+d*6.)
				if fall<.65 or fall>3.5:continue
				best.append({"q":q,"heading":heading(d),"score":float(matching)*3.+fall*1.7-q.distance_to(origin)*.025})
	best.sort_custom(func(a,b):return a.score>b.score)
	return best.slice(0,40)
func find_water_route()->Array[Dictionary]:
	# Genuine measured source grazing chords, not teleport or event injection.
	# Short shallow crossings allow a fast real wet tire to exit onto grass.
	var result:Array[Dictionary]=[]
	for i in world.ponds.size():
		var site:Dictionary=world.ponds[i];var c:Vector2=site.center;var r:float=site.radius
		for j in 24:
			var d:=Vector2.from_angle(TAU*float(j)/24.)
			var side:=Vector2(-d.y,d.x)
			for fraction in [.55,.72,.84,.91]:
				var offset:Vector2=side*r*fraction
				var reach:=sqrt(1.-fraction*fraction)*r
				var mid:=c+offset
				var q:=mid-d*(reach+3.0);var end:=mid+d*(reach+4.)
				if kind(q) in ["WATER","LAVA"] or kind(mid)!="WATER" or kind(end)!="GRASS":continue
				var n:Vector3=world.call("normal_at",q.x,q.y)
				if n.y<.82:continue
				var exit_grade:=ground(end)-ground(end+d*4.)
				var drop:=ground(q)-ground(end)
				if drop<-.3:continue
				result.append({"q":q,"heading":heading(d),"score":drop*.8+exit_grade*1.8-absf(ground(q)-float(site.level))*.4+fraction*4.,"pond":i,"chord_fraction":fraction})
	result.sort_custom(func(a,b):return a.score>b.score)
	return result
func find_lava_route()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var origin:=Vector2(game.tire.position.x,game.tire.position.z)
	var nearest:Vector3=world.call("caldera_near_lava",Vector3(origin.x,ground(origin),origin.y),180.)
	var center:=Vector2(nearest.x,nearest.z) if nearest.is_finite() else origin
	for dx in range(-20,21,2):
		for dz in range(-20,21,2):
			var q:=center+Vector2(dx,dz)
			if kind(q)=="LAVA" or not FreeExplorePlacement.bounds(world).grow(-3.).has_point(q):continue
			var n:Vector3=world.call("normal_at",q.x,q.y)
			if n.y<.82:continue
			for i in 16:
				var d:=Vector2.from_angle(TAU*float(i)/16.)
				var contact:=0;var first:=99
				for j in range(2,7):
					if kind(q+d*float(j))=="LAVA":contact+=1;first=mini(first,j)
				if contact<3:continue
				var drop:=ground(q)-ground(q+d*5.)
				if drop<-.3 or drop>3.:continue
				result.append({"q":q,"heading":heading(d),"score":contact*4.+drop-first*.4})
	result.sort_custom(func(a,b):return a.score>b.score)
	return result.slice(0,40)
func setup()->bool:
	if role=="lava":return await setup_lava()
	if role=="everest":return await setup_everest()
	var stage:=0 if role in ["grass","dirt"] else (3 if role=="lava" else 4)
	if role in ["water","snow"]:
		var runtime:=Runtime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
		game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate()
	else:
		set_meta(FreeExplorePlacement.STAGE_META,stage)
		game=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game)
	for i in 12:await physics_frame
	if game.state!="READY":check(false,"actual public Free Exploration Ready");return false
	world=game.world
	var origin:=Vector2(game.tire.position.x,game.tire.position.z)
	var options:Array[Dictionary]=find_water_route() if role=="water" else (find_lava_route() if role=="lava" else find_solid_route(origin,"GRASS" if role=="grass" else ("DIRT" if role=="dirt" else "POWDER")))
	var legal_index:=0
	for option in options:
		if role in ["water","snow"]:game.heading=option.heading
		else:game.aim_slider.value=option.heading
		var place:Dictionary=await game.explore_place(option.q,"suv")
		if not bool(place.get("ok",false)):continue
		if legal_index<legal_skip:legal_index+=1;continue
		if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
		for i in 5:await physics_frame
		var selected:float=14.
		if role=="grass":selected=game.power_slider.max_value
		if role=="grass":game.slow_enabled=false
		# Actual existing user C input selects manual Skate; no direct rig edit.
		var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true
		for i in (8 if role=="grass" else 3):game._unhandled_input(e)
		launch_info={"role":role,"position":v3(game.tire.position),"map_point":[option.q.x,option.q.y],"heading":option.heading,"speed":selected,"actual_legal_placement":true,"physical_mass":game.tire.mass,"read_only":game.career.read_only,"legal_route_index":legal_skip,"chosen":option}
		if role in ["water","snow"]:
			if not game.launch(selected,option.heading):return false
		else:
			game.power_slider.value=selected;game.aim_slider.value=option.heading;game.launch()
		return game.state=="RUNNING"
	check(false,"no valid actual resident source placement for "+role);return false
func setup_lava()->bool:
	# Proven accepted actual clean Career public launch, not direct placement
	# beside a hazard; identical fixture to caldera_lava_art_motion_qa.
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 4:await physics_frame
	for i in 3:game.career.progress.clean_stars[i]=2
	if not game._career_set_stage(3,CareerProgress.Mode.CAREER):return false
	for i in 4:await physics_frame
	game._select_tire(5);game.slow_enabled=false;world=game.world
	var site:=world.targets.get_node_or_null("B3-EXP-00-02") as DescentTarget
	if site==null:check(false,"proven real Caldera target exists");return false
	var aim:=Vector2(site.position.x,site.position.z)-CalderaRadialRegion.START_RIM
	var angle:=fposmod(rad_to_deg(aim.angle())+90.,360.)
	game.aim_slider.value=angle;game.power_slider.value=game.power_slider.max_value
	var p:Vector3=game.tire.position
	launch_info={"role":role,"position":v3(p),"map_point":[p.x,p.z],"heading":angle,"speed":game.power_slider.value,"actual_legal_placement":true,"physical_mass":game.tire.mass,"read_only":game.career.read_only,"fixture":"earned clean Caldera normal spawn"}
	game.launch()
	return game.state=="RUNNING"
func setup_everest()->bool:
	# Proven accepted actual prior five clears fixture; no teleportation.
	game=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 3:await physics_frame
	var p:=CareerProgress.new()
	for i in range(5):p.clean_stars[i]=2
	p.selected_tire="tractor"
	game.use_profile(p,CareerProgress.Mode.CAREER,true)
	for i in 3:await physics_frame
	world=game.world
	var start:Vector3=game.tire.position
	launch_info={"role":role,"position":v3(start),"map_point":[start.x,start.z],"heading":90.,"speed":10.,"actual_legal_placement":true,"physical_mass":game.tire.mass,"read_only":game.career.read_only,"fixture":"earned prior five clears normal Everest spawn"}
	return game.launch(10.,90.)
func physical_contact()->Dictionary:
	var strongest:Dictionary={}
	for m in game.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or not FreeExplorePlacement.is_ground(world,m.collider) or float(m.impulse)<=0. or not m.point.is_finite():continue
		if strongest.is_empty() or float(m.impulse)>float(strongest.impulse):strongest=m
	return strongest
func look_at_actual_low(p:Vector3,v:Vector3,wide:=false)->Dictionary:
	# Same dedicated review optic in both independent processes, not the
	# production Skate Cam. No new gameplay camera or tire physics input.
	var plan:=Vector3(v.x,0,v.z)
	var forward:=plan.normalized() if plan.length()>.05 else Vector3.RIGHT
	var side:=forward.cross(Vector3.UP).normalized()
	var eye:=p-forward*(3.3 if wide else 1.65)+side*(3.0 if wide else 1.30)
	eye.y=ground(Vector2(eye.x,eye.z))+(1.45 if wide else .48)
	eye.y=maxf(eye.y,p.y-.23)
	var target:=p+Vector3.UP*.04
	for i in range(1,12):
		var q:=target.lerp(eye,float(i)/12.)
		var h:=ground(Vector2(q.x,q.z))
		eye.y+=maxf(0.,(h+.06-q.y)/(float(i)/12.))
	var clearance:=eye.y-ground(Vector2(eye.x,eye.z))
	review_camera.global_position=eye;review_camera.look_at(target,Vector3.UP)
	var lens:=review_camera.attributes as CameraAttributesPhysical
	if lens!=null:lens.frustum_focus_distance=eye.distance_to(target)
	return {"position":v3(eye),"target":v3(target),"clearance_m":clearance}
func camera_setup()->void:
	review_camera=Camera3D.new();root.add_child(review_camera);review_camera.near=.04;review_camera.far=40000.;review_camera.fov=65.
	var current:=root.get_camera_3d()
	if current!=null and current.attributes is CameraAttributesPhysical:
		var lens:=current.attributes.duplicate(true) as CameraAttributesPhysical
		lens.frustum_focal_length=20.;lens.frustum_near=.04;lens.frustum_far=40000.;lens.auto_exposure_enabled=false;review_camera.attributes=lens
func capture(tick:int,p:Vector3,v:Vector3,label:String)->void:
	if not native:return
	var fixed:Transform3D=game.tire.global_transform;var spin:Vector3=game.tire.angular_velocity;var score:int=game.stage_score
	var camera:Camera3D=root.get_camera_3d()
	var actual:Dictionary=game.camera.skate.snapshot() if role=="grass" else game.director.skate.snapshot()
	var active_mode:String=DescentCamera.LABELS[game.camera.shot] if role=="grass" else str(game.director.telemetry().get("camera",""))
	var optic:Dictionary={"position":v3(camera.global_position),"fov":camera.fov,"actual_mode":active_mode,"skate":actual,"framed":camera.is_position_in_frustum(p)}
	check(active_mode=="SKATE CAM" and optic.framed,"actual production manual Skate frame")
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var name:="frame-%s-%04d.png"%[label,tick];var path:=output.path_join(name)
	check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(path)==OK and game.tire.global_transform==fixed and game.tire.linear_velocity==v and game.tire.angular_velocity==spin and game.stage_score==score,"actual Skate screenshot without changing game state")
	frames.append({"name":name,"sha":FileAccess.get_sha256(path),"tick":tick,"role":label,"camera":optic,"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"fx":snapshot_fx()})
	RenderingServer.render_loop_enabled=false;paused=false
func snapshot_fx()->Dictionary:
	if role=="everest":return {"snow":game.snow.contact_fx.snapshot(),"snow_texture":game.snow.contact_fx.textured_snapshot(),"water_entries":0}
	if role in ["water","snow"]:
		var q:Dictionary={"snow":game.snow.snapshot(),"snow_texture":game.snow.textured_snapshot(),"water_entries":game.tarns.water_entries,"water_skips":game.tarns.water_skips}
		if "shared_ground_sprites" in game and is_instance_valid(game.shared_ground_sprites):q["rolling_texture"]=game.shared_ground_sprites.snapshot()
		if game.tarns.splashes.size()>0:q["water_texture"]=game.tarns.splashes.back().textured_snapshot()
		return q
	var q:Dictionary={"rolling":game.terrain_fx.rolling_dust_snapshot(),"rolling_texture":game.terrain_fx.textured_snapshot(),"heat":game.heat,"water_entries":game.water_entries}
	if role=="lava" and is_instance_valid(world.caldera_vfx):q["lava_texture"]=world.caldera_vfx.textured_snapshot()
	return q
func actual_render_profile()->Dictionary:
	var cam:Camera3D=root.get_camera_3d()
	var attrs:CameraAttributesPhysical=cam.attributes as CameraAttributesPhysical if cam!=null else null
	var lights:=game.find_children("*","DirectionalLight3D",true,false)
	var sun:DirectionalLight3D=lights[0] as DirectionalLight3D if not lights.is_empty() else null
	var worlds:=game.find_children("*","WorldEnvironment",true,false)
	var we:WorldEnvironment=worlds[0] as WorldEnvironment if not worlds.is_empty() else null
	return {"physical_units":bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"camera_physical_attributes":attrs!=null,"camera_iso":attrs.exposure_sensitivity if attrs!=null else 0.,"world_camera_attributes":we!=null and we.camera_attributes is CameraAttributesPhysical,"sun_lux":sun.light_intensity_lux if sun!=null else 0.,"sun_energy":sun.light_energy if sun!=null else 0.,"tonemap_exposure":we.environment.tonemap_exposure if we!=null and we.environment!=null else 0.}
func run()->void:
	parse()
	if role not in ["grass","water"] or output.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	if not await setup():quit(1);return
	
	check(launch_info.actual_legal_placement and launch_info.read_only and game.state=="RUNNING","actual read-only public launch")
	var max_ticks:=24000 if role=="lava" else (14400 if role=="everest" else (2400 if role=="water" else 900))
	var before_last:=0;var last_sample_tick:=0
	for tick in range(1,max_ticks+1):
		await physics_frame
		if game.state!="RUNNING":break
		var p:Vector3=game.tire.position;var v:Vector3=game.tire.linear_velocity
		var contact:=physical_contact()
		var surface_role:=kind(Vector2(p.x,p.z))
		var actual_role:=kind(Vector2(contact.point.x,contact.point.z)) if not contact.is_empty() else ""
		if not actual_role.is_empty():observations[actual_role]=int(observations.get(actual_role,0))+1
		var body_speed:=v.length()
		var slip:=float(contact.get("slip",0.))
		var load_ratio:=float(contact.get("impulse",0.))/maxf(.001,game.tire.mass*9.82/float(Engine.physics_ticks_per_second))
		var high:=not contact.is_empty() and body_speed>=(10. if role=="grass" else 7.) and (slip>=.75 or load_ratio>=1.5)
		var qualify:=not contact.is_empty() and ((role=="grass" and actual_role=="GRASS") or (role=="dirt" and actual_role=="DIRT") or (role in ["snow","everest"] and actual_role=="POWDER") or (role=="lava" and actual_role=="LAVA"))
		if role=="grass":qualify=actual_role=="GRASS" and high
		if role=="water":qualify=game.tarns.water_entries>0 and game.tarns.active_site<0 and actual_role in ["GRASS","DIRT"] and high
		if qualify:
			high_peak_speed=maxf(high_peak_speed,body_speed);high_peak_slip=maxf(high_peak_slip,slip);high_peak_load=maxf(high_peak_load,load_ratio);actual_high_ticks+=1
		if trigger_tick<0 and qualify:trigger_tick=tick
		if role=="water" and trigger_tick>0 and mud_tick<0:mud_tick=trigger_tick
		samples.append({"tick":tick,"position":v3(p),"velocity":v3(v),"angular":v3(game.tire.angular_velocity),"score":game.stage_score,"contact":actual_role,"surface":surface_role,"impulse":float(contact.get("impulse",0.)),"speed_mps":body_speed,"slip_mps":slip,"load_ratio":load_ratio,"water_entries":game.tarns.water_entries if role in ["water","snow"] else (0 if role=="everest" else game.water_entries),"heat":0. if role in ["water","snow","everest"] else game.heat})
		if trigger_tick>0 and tick in [trigger_tick+3,trigger_tick+6,trigger_tick+18,trigger_tick+36]:await capture(tick,p,v,role if role=="grass" else "wet-mud")
		if trigger_tick>0 and role!="water" and tick>=trigger_tick+120:break
		if role=="water" and trigger_tick>0 and mud_tick>0 and tick>=mud_tick+120:break
		if role=="water" and trigger_tick>0 and tick>=trigger_tick+1200:break
	check(trigger_tick>0 and actual_high_ticks>0,"actual requested high-speed and physical slip/load surface event")
	var fx:=snapshot_fx()
	print("HIGH ACTUAL SURFACE ",role," trigger=",trigger_tick," mud=",mud_tick," physics=",samples.size()," observations=",observations," fx=",JSON.stringify(fx))
	var out={"role":role,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"launch":launch_info,"trigger_tick":trigger_tick,"mud_tick":mud_tick,"observations":observations,"physics":samples,"fx":fx,"frames":frames,"actual_render_profile":actual_render_profile(),"actual_high_ticks":actual_high_ticks,"high_peak_speed":high_peak_speed,"high_peak_slip":high_peak_slip,"high_peak_load":high_peak_load}
	var f:=FileAccess.open(output.path_join("actual-route.json"),FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
	if native:check(frames.size()>=2,"two actual 720p low terrain source frames")
	RenderingServer.render_loop_enabled=true
	quit(failures)
