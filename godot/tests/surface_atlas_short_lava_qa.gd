extends SceneTree
# Public Free Exploration placement and ordinary legal launch only.
# Each process observes real solver contacts / water penetration. No injected
# events, velocity, transforms or scores after release. Optional actual
# independent native low camera is paused only for evidence framebuffers.
const Runtime=preload("res://scripts/career_runtime.gd")
var role:=""
var output:=""
var native:=false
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
				if fall<.08 or fall>3.5:continue
				best.append({"q":q,"heading":heading(d),"score":float(matching)*3.+clampf(fall,0.,2.)-q.distance_to(origin)*.05})
	best.sort_custom(func(a,b):return a.score>b.score)
	return best.slice(0,40)
func find_water_route()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for i in world.ponds.size():
		var site:Dictionary=world.ponds[i];var c:Vector2=site.center;var r:float=site.radius
		for j in 16:
			var d:=Vector2.from_angle(TAU*float(j)/16.)
			var q:=c-d*(r+3.0);var end:=c+d*(r+4.)
			if kind(q) in ["WATER","LAVA"]:continue
			var n:Vector3=world.call("normal_at",q.x,q.y)
			if n.y<.82:continue
			var dry_end:=kind(end)=="GRASS"
			var drop:=ground(q)-ground(end)
			result.append({"q":q,"heading":heading(d),"score":drop*.3+float(dry_end)*8.-absf(ground(q)-float(site.level))*.5,"pond":i})
	result.sort_custom(func(a,b):return a.score>b.score)
	return result
func find_lava_route()->Array[Dictionary]:
	# Actual source radial volcanic pool contours, not a forced tire event.
	# Inherited nearest_lava only searches a 24m grid around the summit.
	# Choose safe dry basalt seats outside the known authored boundaries,
	# and launch legally into a genuine contiguous source hazard.
	var result:Array[Dictionary]=[]
	var origin:=Vector2(game.tire.position.x,game.tire.position.z)
	for pool in CalderaRadialRegion.RADIAL_POOLS:
		var center:=Vector2(pool.x,pool.y);var radii:=Vector2(pool.z,pool.w)
		for i in 48:
			var radial:=Vector2.from_angle(TAU*float(i)/48.)
			var rim:=center+radial*radii
			var d:Vector2=(center-rim).normalized()
			for pad in [2.,3.5,5.,7.]:
				var q:Vector2=rim-d*float(pad)
				if kind(q)=="LAVA" or not FreeExplorePlacement.bounds(world).grow(-3.).has_point(q):continue
				var n:Vector3=world.call("normal_at",q.x,q.y)
				if n.y<.82:continue
				var contact:=0;var first:=99
				for j in range(2,10):
					if kind(q+d*float(j))=="LAVA":contact+=1;first=mini(first,j)
				if contact<3:continue
				var drop:=ground(q)-ground(q+d*6.)
				if drop<-.5 or drop>3.5:continue
				result.append({"q":q,"heading":heading(d),"score":contact*4.+drop-first*.4-q.distance_to(origin)*.0005})
	result.sort_custom(func(a,b):return a.score>b.score)
	return result.slice(0,120)
func setup()->bool:
	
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
	for option in options:
		if role in ["water","snow"]:game.heading=option.heading
		else:game.aim_slider.value=option.heading
		var place:Dictionary=await game.explore_place(option.q,"suv")
		if not bool(place.get("ok",false)):continue
		if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
		for i in 5:await physics_frame
		var selected:float=8. if role in ["grass","dirt"] else (12. if role=="water" else (6. if role=="lava" else 8.))
		launch_info={"role":role,"position":v3(game.tire.position),"map_point":[option.q.x,option.q.y],"heading":option.heading,"speed":selected,"actual_legal_placement":true,"physical_mass":game.tire.mass,"read_only":game.career.read_only}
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
	var previous:=root.get_camera_3d()
	paused=true
	var optic:=look_at_actual_low(p,v,label.ends_with("-action"));review_camera.make_current()
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var name:="frame-%s-%04d.png"%[label,tick];var path:=output.path_join(name)
	check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(path)==OK and game.tire.global_transform==fixed and game.tire.linear_velocity==v and game.tire.angular_velocity==spin and game.stage_score==score and optic.clearance_m>=.47,"actual near-ground screenshot without changing game state")
	frames.append({"name":name,"sha":FileAccess.get_sha256(path),"tick":tick,"role":label,"camera":optic,"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"fx":snapshot_fx()})
	if is_instance_valid(previous):previous.make_current()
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
func run()->void:
	parse()
	if role not in ["grass","dirt","snow","water","lava","everest"] or output.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	if not await setup():quit(1);return
	if native:camera_setup()
	check(launch_info.actual_legal_placement and launch_info.read_only and game.state=="RUNNING","actual read-only public launch")
	var max_ticks:=1800 if role=="lava" else (14400 if role=="everest" else (2400 if role=="water" else 900))
	var before_last:=0;var last_sample_tick:=0
	for tick in range(1,max_ticks+1):
		await physics_frame
		if game.state!="RUNNING":break
		var p:Vector3=game.tire.position;var v:Vector3=game.tire.linear_velocity
		var contact:=physical_contact()
		var surface_role:=kind(Vector2(p.x,p.z))
		var actual_role:=kind(Vector2(contact.point.x,contact.point.z)) if not contact.is_empty() else ""
		if not actual_role.is_empty():observations[actual_role]=int(observations.get(actual_role,0))+1
		var qualify:=not contact.is_empty() and ((role=="grass" and actual_role=="GRASS") or (role=="dirt" and actual_role=="DIRT") or (role in ["snow","everest"] and actual_role=="POWDER") or (role=="lava" and actual_role=="LAVA"))
		if role=="water":qualify=game.tarns.water_entries>0
		if trigger_tick<0 and qualify:trigger_tick=tick
		if role=="water" and trigger_tick>0 and mud_tick<0 and game.tarns.water_entries>0 and game.tarns.active_site<0 and actual_role=="GRASS":mud_tick=tick
		samples.append({"tick":tick,"position":v3(p),"velocity":v3(v),"angular":v3(game.tire.angular_velocity),"score":game.stage_score,"contact":actual_role,"surface":surface_role,"impulse":float(contact.get("impulse",0.)),"water_entries":game.tarns.water_entries if role in ["water","snow"] else (0 if role=="everest" else game.water_entries),"heat":0. if role in ["water","snow","everest"] else game.heat})
		if trigger_tick>0 and tick in [trigger_tick+12,trigger_tick+30]:await capture(tick,p,v,role)
		if trigger_tick>0 and tick==trigger_tick+6:await capture(tick,p,v,role+"-action")
		if role=="water" and mud_tick>0 and tick==mud_tick+30:await capture(tick,p,v,"wet-mud")
		if trigger_tick>0 and role!="water" and tick>=trigger_tick+120:break
		if role=="water" and trigger_tick>0 and mud_tick>0 and tick>=mud_tick+120:break
		if role=="water" and trigger_tick>0 and tick>=trigger_tick+1200:break
	check(trigger_tick>0,"actual requested surface event")
	var fx:=snapshot_fx()
	print("ATLAS ACTUAL SURFACE ",role," trigger=",trigger_tick," mud=",mud_tick," physics=",samples.size()," observations=",observations," fx=",JSON.stringify(fx))
	var out={"role":role,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"launch":launch_info,"trigger_tick":trigger_tick,"mud_tick":mud_tick,"observations":observations,"physics":samples,"fx":fx,"frames":frames}
	var f:=FileAccess.open(output.path_join("actual-route.json"),FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
	if native:check(frames.size()>=2,"two actual 720p low terrain source frames")
	RenderingServer.render_loop_enabled=true
	quit(failures)
