extends SceneTree
## Source-only native geographic Swiss pond capture. Actual stage, existing authored shallow tarn, real solver/contact FX.
## Developer-staged physically clear approach, declared momentum; not a natural career playthrough.
const Progress=preload("res://scripts/career_progress.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const FPS:=30
const N:=150
const SPEED:=22.0 # 79.2 km/h staged simulated downhill momentum, not a normal launch-power claim.
var g:Node3D
var output:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var route:Dictionary={}
var staged_p:=Vector3.ZERO
var staged_v:=Vector3.ZERO
var staged_spin:=Vector3.ZERO
var capture_first_frame:=0
var capture_tire_id:=""
var capture_mass:=0.0
var capture_radius:=0.0
var capture_width:=0.0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,msg:String)->void:
	if not ok:errors.append(msg);printerr(msg)
func finish(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false;Engine.time_scale=1.0
	if is_instance_valid(g):g.career.cancel();g.trace.close()
	quit(code)
func _chords()->Array[Dictionary]:
	# Actual bathymetry is not a perfect circle. Search bounded sampled dry/wet runs on real terrain.
	# Choose a shorter continuous wet chord so a high-speed five-second take can show genuine onward roll.
	var candidates:Array[Dictionary]=[]
	for i in g.world.ponds.size():
		var pond:Dictionary=g.world.ponds[i];var center:Vector2=pond.center;var r:float=pond.radius
		for j in 8:
			var angle:=TAU*float(j)/8.0;var direction:=Vector2(cos(angle),sin(angle));var side:=Vector2(-direction.y,direction.x)
			for offset:float in [0.0,.28,-.28,.45,-.45]:
				var origin:=center+side*r*offset
				var first:=INF;var last:=-INF;var deepest:=0.0;var wet_seen:=false;var ended:=false;var disconnected:=false
				for k in range(-23,24):
					var along:=float(k)*1.5;var p:=origin+direction*along;var wet:bool=g.world.water_site_at(p.x,p.y)==i
					if wet:
						if ended:disconnected=true;break
						first=minf(first,along);last=maxf(last,along);wet_seen=true
						deepest=maxf(deepest,float(pond.level)-g.world.height(p.x,p.y))
					elif wet_seen:ended=true
				if disconnected or not wet_seen or last-first<12.0 or last-first>34.0 or deepest<.10:continue
				var start:=origin+direction*(first-7.5);var end:=origin+direction*(last+7.5)
				if g.world.water_site_at(start.x,start.y)>=0 or g.world.water_site_at(end.x,end.y)>=0:continue
				if g.world.normal_at(start.x,start.y).y<.72 or g.world.normal_at(end.x,end.y).y<.65:continue
				var hs:float=g.world.height(start.x,start.y);var he:float=g.world.height(end.x,end.y)
				if he-hs>2.0:continue
				var bank_clear:=true;var last_height:=hs
				for k in 5:
					var p:=start.lerp(origin+direction*first,float(k+1)/5.0);var h:float=g.world.height(p.x,p.y)
					if h-last_height>.85:bank_clear=false;break
					last_height=h
				if not bank_clear:continue
				candidates.append({"pond":i,"center":center,"line_origin":origin,"direction":direction,"first_wet_t":first,"last_wet_t":last,"start":start,"end":end,"wet_chord_m":last-first,"deepest_m":deepest,"bank_drop_m":hs-he,"priority":clampf(hs-he,-2.0,12.0)+deepest*6.0-absf(last-first-22.0)*.20})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.priority)>float(b.priority))
	return candidates
func _seat(p:Vector2,dir:Vector2)->float:
	# Same sampled cylinder footprint support as actual Swiss stage/verified shoreline fixture.
	var top:float=g.world.height(p.x,p.y)+capture_radius
	var axis:=Vector2(-dir.y,dir.x)
	for i in 13:
		var theta:=lerpf(-PI*.5,PI*.5,float(i)/12.)
		for side in [-.5,-.25,0.,.25,.5]:
			var q:=p+dir*capture_radius*sin(theta)+axis*capture_width*float(side)
			top=maxf(top,g.world.height(q.x,q.y)+capture_radius*cos(theta))
	return top+.12
func _prepare_route()->bool:
	var candidates:=_chords();print("SWISS POND TAKE actual dry/wet chord candidates=",candidates.size())
	for i in mini(3,candidates.size()):
		var candidate:Dictionary=candidates[i];var p:Vector2=candidate.start;var dir:Vector2=candidate.direction
		var start:=Vector3(p.x,_seat(p,dir),p.y);var flat:=Vector3(dir.x,0,dir.y)
		if g.world.outside_map(start) or not start.is_finite():continue
		var destination:Vector2=candidate.end
		if g.world.outside_map(Vector3(destination.x,g.world.height(destination.x,destination.y)+capture_radius,destination.y)):continue
		g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation.y=atan2(-flat.z,flat.x)
		g.world.request_chunks(start,flat*SPEED);g.targets.sync(start);g.landmarks.sync(start)
		await ticks(4)
		var shape:CollisionShape3D
		for child in g.tire.get_children():
			if child is CollisionShape3D:shape=child;break
		if shape==null:return false
		var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
		var placement:=PhysicsShapeQueryParameters3D.new();placement.shape=shape.shape;placement.transform=shape.global_transform;placement.collision_mask=1|2;placement.exclude=[g.tire.get_rid()]
		if not space.intersect_shape(placement,8).is_empty():continue
		# Reject authored prop blockers in the approach and wet chord. Terrain itself remains authoritative.
		var end:Vector2=candidate.end;var aim_end:=Vector3(end.x,g.world.height(end.x,end.y)+capture_radius,end.y)
		var obstacle:=PhysicsRayQueryParameters3D.create(start,aim_end,2);obstacle.exclude=[g.tire.get_rid()]
		if not space.intersect_ray(obstacle).is_empty():continue
		route=candidate;staged_p=start
		staged_v=flat.slide(g.world.normal_at(p.x,p.y)).normalized()*SPEED
		staged_spin=Vector3.UP.cross(flat)*CareerLaunchProfile.launch_spin(SPEED,capture_radius)
		return true
	return false
func _press_c()->void:
	var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
func _splash_witness(cam:Camera3D)->Dictionary:
	# Actual visual effect objects allocated by SwissTarns after real penetration (no fabricated spray or scores).
	var active:=0;var visible_drops:=0;var visible_mist:=0;var peak_y:=0.0;var total_drops:=0;var total_mist:=0;var ripple_count:int=g.tarns.impacts.size();var spots:Array=[]
	for splash:LakeSplash in g.tarns.splashes:
		if not is_instance_valid(splash) or splash.drops==null or splash.mist==null:continue
		active+=1;total_drops+=splash.drops.instance_count;total_mist+=splash.mist.instance_count
		var local_drops:=0;var local_mist:=0
		for i in splash.drops.instance_count:
			if splash.drops.get_instance_color(i).a<.05:continue
			var tr:=splash.drops.get_instance_transform(i);var point:=splash.to_global(tr.origin)
			if not cam.is_position_in_frustum(point):continue
			var extent:float=maxf(tr.basis.x.length(),tr.basis.y.length())
			var px:float=cam.unproject_position(point).distance_to(cam.unproject_position(point+cam.global_basis.y*extent))
			if px<1.0:continue
			local_drops+=1;peak_y=maxf(peak_y,tr.origin.y)
		for i in splash.mist.instance_count:
			if splash.mist.get_instance_color(i).a<.05:continue
			var tr:=splash.mist.get_instance_transform(i)
			if cam.is_position_in_frustum(splash.to_global(tr.origin)):local_mist+=1
		visible_drops+=local_drops;visible_mist+=local_mist
		spots.append({"position":LabTrace.vec(splash.global_position),"age":g.tarns.clock-splash.born,"strength":splash.strength,"visible_drops":local_drops,"visible_mist":local_mist})
	return {"active_real_splashes":active,"ripple_count":ripple_count,"total_drops":total_drops,"total_mist":total_mist,"projected_visible_drops":visible_drops,"projected_visible_mist":visible_mist,"peak_visible_height_m":peak_y,"spots":spots,"actual_visual_objects_not_physical_particles":true}
func _snap(i:int)->void:
	var cam:EverestScaleDirector=g.director;var p:Vector3=g.tire.global_position
	var fit:=Fit.projected(cam,p,g.tire.global_basis,capture_radius,capture_width);var rect:Rect2=fit.bounds
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var file:=output.path_join("frame_%04d.png"%i)
	if im.save_png(file)!=OK:require(false,"PNG write failed %d"%i);return
	var actual_site:int=g.world.water_site_at(p.x,p.z);var penetration:=clampf(g.world.water_surface_at(p.x,p.z)-(p.y-capture_radius),0.,capture_radius*2.) if actual_site>=0 else 0.0
	var origin:Vector2=route.line_origin;var dir:Vector2=route.direction;var along:float=(Vector2(p.x,p.z)-origin).dot(dir)
	var eye:=cam.global_position;var ground_clearance:float=eye.y-g.world.height(eye.x,eye.z);var eye_site:int=g.world.water_site_at(eye.x,eye.z)
	var water_clearance:float=eye.y-g.world.water_surface_at(eye.x,eye.z) if eye_site>=0 else 999.0
	var skate:Dictionary=cam.skate.snapshot()
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"simulation_seconds":g.elapsed,"time_factor":Engine.time_scale,"tire":LabTrace.vec(p),"speed_mps":g.tire.linear_velocity.length(),"velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"path_m":g.path_length,"along_chord_m":along,"state":g.state,"actual_site":actual_site,"active_water_site":g.tarns.active_site,"actual_penetration_m":penetration,"entries":g.tarns.water_entries,"skips":g.tarns.water_skips,"wet_seconds":g.tarns.wet_duration,"tire_in_frame":fit.full,"tire_height_ratio":rect.size.y,"bounds":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"camera":LabTrace.vec(eye),"camera_distance_m":eye.distance_to(p),"camera_ground_clearance_m":ground_clearance,"camera_water_clearance_m":water_clearance,"camera_view":cam.view,"camera_sphere_clear":skate.get("camera_sphere_clear",false),"scene_lens_overlay_visible":is_instance_valid(g.lens_fx) and g.lens_fx.visible,"optic_profile":cam.optic.profile,"splash":_splash_witness(cam),"surface":g.world.surface_kind(p.x,p.z),"snow_contact":g.snow.snapshot(),"score":g.stage_score,"hit_ids":g.hit_ids.keys(),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(file)})
func _manifest()->void:
	var rd:=RenderingServer.get_rendering_device();var route_record:Dictionary={}
	if not route.is_empty():
		for k in route:
			var v=route[k];route_record[k]=[v.x,v.y] if v is Vector2 else v
	var doc:Dictionary={"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"staged_not_natural":true,"actual_geographic_swiss":true,"staged_start":LabTrace.vec(staged_p),"staged_velocity":LabTrace.vec(staged_v),"staged_spin":LabTrace.vec(staged_spin),"actual_route":route_record,"tire_id":capture_tire_id,"tire_mass_kg":capture_mass,"fps":FPS,"capture_start_engine_frame":capture_first_frame,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"actual_runtime_events":g.events if is_instance_valid(g) else [],"score_events":g.score_events if is_instance_valid(g) else [],"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f==null:require(false,"Manifest write failed");return
	f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":finish(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	var profile:=Progress.new();profile.clean_stars=[3,3,3,3,3,3];profile.mastery_stars=[3,3,3,3,3,3];profile.selected_tire="suv"
	g.use_profile(profile,Progress.Mode.MASTERY,true);await ticks(5)
	if g.state!="READY" or not g.career.read_only or not g.world.is_true_scale_swiss() or g.selected_tire_id!="suv":require(false,"Actual geographic Swiss legal SUV fixture unavailable");_manifest();finish(3);return
	capture_tire_id=g.selected_tire_id;capture_mass=g.tire.mass;capture_radius=g.radius;capture_width=g.spec.width
	if not await _prepare_route():require(false,"No measured physically clear authored wet chord");_manifest();finish(4);return
	var flat:Vector2=route.direction;var heading:=fposmod(rad_to_deg(atan2(flat.x,-flat.y)),360.0)
	var release_speed:=CareerLaunchProfile.speed_range(g.spec).y
	# The real launch establishes the normal actual career attempt; staged position and velocity supplied before the next physics tick.
	if not g.launch(release_speed,heading) or g.stage_score!=0 or not g.hit_ids.is_empty():require(false,"Staged release must start with zero actual hits/score");_manifest();finish(4);return
	g.tire.freeze=true;g.tire.global_position=staged_p;g.tire.rotation.y=atan2(-flat.y,flat.x);g.last_position=staged_p
	g.director.start_measurement(g.tire);g.director.ready_ground_view(g.world,g.tire,capture_radius,1.0/FPS,Vector3(flat.x,0,flat.y))
	# Select real manual Skate through the public C control (three cycles), not a new camera or pose after release.
	for i in 3:_press_c()
	if g.director.manual_view!=3 or g.director.formation_enabled:require(false,"Actual public C did not select close manual Skate");_manifest();finish(4);return
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	paused=true;RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	require(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Run with actual --fixed-fps 30 game process delta")
	if not errors.is_empty():_manifest();finish(4);return
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=staged_v;g.tire.angular_velocity=staged_spin
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames()
		await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	var actual_entry:=false;var actual_exit:=false;var entry_speed:=0.0;var physical_wet:=0;var visible_pairs:=0;var full:=0;var close:=0;var skate_count:=0;var clear_count:=0;var unique:Dictionary={};var first_frame:=-1;var last_tick:=-1;var advanced:=0;var reached_wet:=false;var pre_entry_dry_frames:=0;var dry_exit_path:=-1.0;var dry_exit_along:=-INF;var dry_frames:=0;var sustained_dry:=0.0;var max_dry_forward:=0.0;var peak_drops:=0;var max_spray_height:=0.0
	for e:Dictionary in g.events:
		if int(e.data.get("pond",-1))!=int(route.pond):continue
		if e.event=="water_entry":actual_entry=true;entry_speed=maxf(entry_speed,float(e.data.speed_mps))
		if e.event=="water_exit":actual_exit=true
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		require(row.engine_process_frame==first_frame+row.frame,"Every actual process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:advanced+=1
		last_tick=row.physics_tick;unique[row.sha256]=true
		if row.actual_site==route.pond and row.active_water_site==route.pond and row.actual_penetration_m>.01:physical_wet+=1;reached_wet=true
		elif not reached_wet and row.actual_site<0 and row.active_water_site<0:pre_entry_dry_frames+=1
		if row.tire_in_frame:full+=1
		if row.tire_height_ratio>=.10 and row.tire_height_ratio<=.90 and row.camera_distance_m<=11.0:close+=1
		if row.camera_view==EverestScaleDirector.View.SKATE:skate_count+=1
		if row.camera_sphere_clear and row.camera_ground_clearance_m>.20 and row.camera_water_clearance_m>.015:clear_count+=1
		peak_drops=maxi(peak_drops,row.splash.projected_visible_drops);max_spray_height=maxf(max_spray_height,row.splash.peak_visible_height_m)
		if row.tire_in_frame and row.splash.projected_visible_drops>=8 and row.splash.ripple_count>0:visible_pairs+=1
		# Exit is the far dry bank, not a momentary airborne gap inside the same pond.
		if reached_wet and row.actual_site<0 and row.active_water_site<0 and row.along_chord_m>=float(route.last_wet_t)-1.0 and row.state=="RUNNING" and row.speed_mps>=3.0:
			if dry_exit_path<0.0:dry_exit_path=row.path_m;dry_exit_along=row.along_chord_m
			dry_frames+=1;sustained_dry=maxf(sustained_dry,row.path_m-dry_exit_path);max_dry_forward=maxf(max_dry_forward,row.along_chord_m-dry_exit_along)
		elif dry_frames>0:dry_frames=0;dry_exit_path=-1.0;dry_exit_along=-INF;sustained_dry=0.0;max_dry_forward=0.0
	require(rows.size()==N and unique.size()>=N*.97 and advanced>=N*.90,"150 distinct actual 720p frames and physically advancing ticks")
	require(actual_entry and actual_exit and entry_speed>=12.0 and pre_entry_dry_frames>=3 and physical_wet>=2 and g.tarns.visited.has(route.pond),"Actual dry approach, named pond physical penetration, high-speed real entry and exit")
	require(visible_pairs>=6 and peak_drops>=12 and max_spray_height>=.35,"Actual emitted splash drops/ripple and readable paired tire frames (projection, not occlusion proof)")
	require(dry_frames>=12 and sustained_dry>=4.0 and max_dry_forward>=3.0 and g.state=="RUNNING","Actual far dry bank exit and sustained forward roll, no forced stop or teleport")
	require(full>=N*.85 and close>=N*.70 and skate_count>=N*.95 and clear_count>=N*.90 and is_equal_approx(Engine.time_scale,1.0),"Close actual Skate, full tire, real camera safety and continuous normal time")
	_manifest();print("SWISS POND TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," pond=",route.pond," entry_mps=",entry_speed," wet_frames=",physical_wet," projected_splash_pairs=",visible_pairs," dry_continuation_m=",sustained_dry," frames=",rows.size())
	finish(0 if errors.is_empty() else 1)
