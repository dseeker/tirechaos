extends SceneTree
## Source-only native capture, never part of player navigation or career progress.
## Real authored Everest target, developer-staged start, subsequent Jolt/ledger/camera untouched.
const Progress=preload("res://scripts/career_progress.gd")
const FPS:=30
const N:=150
const SPEED:=100.0/3.6
var g:Node3D
var output:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var target:RigidBody3D
var target_id:=""
var staged_p:=Vector3.ZERO
var initial_target:=Vector3.ZERO
var frame_radius:=0.0
var capture_start_frame:=0
func _initialize()->void:call_deferred("run")
func fail(s:String)->void:
	errors.append(s);printerr(s)
func need(ok:bool,s:String)->void:
	if not ok:fail(s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _exit(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false
	Engine.time_scale=1.0
	if is_instance_valid(g):
		g.career.cancel();g.trace.close()
	quit(code)
func _target()->RigidBody3D:
	var summit:Vector3=g.world.summit_position()
	var selected:RigidBody3D
	var closest:=INF
	for b:RigidBody3D in g.targets.live.values():
		var d:=b.position.distance_to(summit)
		if d<closest:selected=b;closest=d
	if is_instance_valid(selected):return selected
	var candidate:Dictionary={}
	for list in g.targets.placements.values():
		for item in list:
			var d:float=item.position.distance_to(Vector2(summit.x,summit.z))
			if d<closest:closest=d;candidate=item
	if not candidate.is_empty():
		var site:=Vector3(candidate.position.x,g.world.height(candidate.position.x,candidate.position.y)+1.0,candidate.position.y)
		g.world.request_chunks(site);g.targets.sync(site)
		selected=g.targets.live.get(candidate.id)
	return selected
func _bounds(cam:Camera3D,p:Vector3,r:float)->Rect2:
	# Conservative bounding sphere on screen, not just projected center.
	var viewport:=root.get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for x:float in [-1.,1.]:
		for y:float in [-1.,1.]:
			for z:float in [-1.,1.]:
				var point:=p+cam.global_basis*Vector3(x,y,z)*r
				if cam.is_position_behind(point):return Rect2(-1,-1,3,3)
				var uv:=cam.unproject_position(point)/viewport
				lo=lo.min(uv);hi=hi.max(uv)
	return Rect2(lo,hi-lo)
func _snap(i:int)->void:
	var cam:EverestScaleDirector=g.director
	var seq:ImpactCinematic=cam.impact_cinematic
	var p:Vector3=g.tire.global_position
	var bounds:=_bounds(cam,p,frame_radius)
	var im:=root.get_texture().get_image()
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:
		fail("Missing actual 720p rendered frame %d"%i);return
	var path:=output.path_join("frame_%04d.png"%i)
	if im.save_png(path)!=OK:fail("Cannot save actual rendered frame %d"%i);return
	var full:=bounds.position.x>=0.0 and bounds.position.y>=0.0 and bounds.end.x<=1.0 and bounds.end.y<=1.0
	var row:Dictionary={"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"simulation_seconds":g.elapsed,"time_factor":Engine.time_scale,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"speed_mps":g.tire.linear_velocity.length(),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"clearance_m":p.y-g.world.height(p.x,p.z)-g.radius,"camera":LabTrace.vec(cam.global_position),"camera_distance_m":cam.global_position.distance_to(p),"relative_camera":LabTrace.vec(cam.global_position-p),"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"camera_shot":cam.view,"full_conservative_tire_frame":full,"bounds":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],"tire_height_ratio":bounds.size.y,"tire_center_framed":cam.is_position_in_frustum(p),"target_pos":LabTrace.vec(target.global_position) if is_instance_valid(target) else [],"target_framed":is_instance_valid(target) and cam.is_position_in_frustum(target.global_position),"impact_active":seq.active,"impact_elapsed":seq.elapsed,"impact_paired":seq.paired,"focus":LabTrace.vec(seq.last_focus),"focal_mm":cam.optic.focal_mm,"optic_profile":cam.optic.profile,"scene_lens_overlay_visible":is_instance_valid(g.lens_fx) and g.lens_fx.visible,"score":g.stage_score,"hit_ids":g.hit_ids.keys(),"snow_releases":g.snow_releases,"snow_contact_fx":g.snow.contact_fx.snapshot(),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(path)}
	rows.append(row)
func _write_manifest()->void:
	var method:=RenderingServer.get_current_rendering_method()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"source_sha":source_sha,"renderer":method,"driver":driver,"device":device.get_device_name() if device else RenderingServer.get_video_adapter_name(),"staged_not_natural":true,"staged_start":LabTrace.vec(staged_p),"staged_velocity":LabTrace.vec(Vector3.DOWN*SPEED),"staged_target_id":target_id,"target_initial_pos":LabTrace.vec(initial_target),"tire_id":g.selected_tire_id,"tire_mass_kg":g.tire.mass,"fps":FPS,"capture_start_engine_frame":capture_start_frame,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"runtime_physics_events":g.events,"score_events":g.score_events,"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var out:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if out==null:fail("Cannot write capture manifest");return
	out.store_string(JSON.stringify(doc,"\t")+"\n");out.close()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":_exit(2);return
	if DirAccess.dir_exists_absolute(output):printerr("Capture requires a new output directory; no overwrite");_exit(2);return
	if DirAccess.make_dir_recursive_absolute(output)!=OK:_exit(2);return
	ImpactCinematic.developer_fixed_capture_clock=true
	Engine.time_scale=1.0
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);await ticks(3)
	var p:=Progress.new();p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="heavy_truck"
	g.use_profile(p,Progress.Mode.MASTERY,true);await ticks(5)
	if g.state!="READY" or g.tire.mass<=10.0 or not g.world.is_true_scale_everest():_exit(3);return
	target=_target()
	if not is_instance_valid(target):_exit(3);return
	target_id=target.get_meta("target_id");initial_target=target.global_position
	var target_extent:=1.0
	for child in target.get_children():
		if child is CollisionShape3D:
			var shape:Shape3D=child.shape
			if shape is SphereShape3D:target_extent=maxf(target_extent,shape.radius+absf(child.position.y))
			elif shape is BoxShape3D:target_extent=maxf(target_extent,shape.size.length()*.5+absf(child.position.y))
	if not g.launch(8.0,90.0) or g.stage_score!=0 or not g.hit_ids.is_empty():_exit(3);return
	# Developer-only staged initial conditions: actual 100 km/h downward beside an existing authored target.
	# No contact, score, target, effects, camera pose, or motion is injected after release.
	staged_p=target.global_position+Vector3.UP*(target_extent+g.radius+8.0)
	frame_radius=sqrt(g.radius*g.radius+pow(float(g.spec.width)*.5,2.0))
	g.tire.freeze=true;g.tire.global_position=staged_p;g.last_position=staged_p
	g.director.start_measurement(g.tire);g.director.manual_view=0;g.director.formation_enabled=false
	g.director.global_position=staged_p+Vector3(4.5,1.3,1.9);g.director.look_at(staged_p,Vector3.UP)
	for c in g.find_children("*","CanvasLayer",true,false):
		# The scene optical pass is also a CanvasLayer; preserve actual lens effects.
		if c!=g.lens_fx:c.visible=false
	# Optional MovieWriter also captures setup frames; manifest records engine frame bounds for later trimming.
	# Fixed logical FPS checked from unscaled process delta BEFORE each actual game update.
	await process_frame
	need(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Run with --fixed-fps 30; engine process delta did not match")
	if not errors.is_empty():_write_manifest();_exit(4);return
	g.tire.freeze=false;g.tire.linear_velocity=Vector3.DOWN*SPEED;g.tire.angular_velocity=Vector3.RIGHT*CareerLaunchProfile.launch_spin(SPEED,g.radius)
	for i in N:
		await process_frame
		if i==0:capture_start_frame=Engine.get_process_frames()
		await RenderingServer.frame_post_draw
		_snap(i)
		if not errors.is_empty():break
	var hits:=[]
	for e:Dictionary in g.score_events:
		if e.event=="physical_target_hit" and e.data.id==target_id and e.data.source=="tire":hits.append(e.data)
	need(rows.size()==N,"Exactly 150 actual frames required")
	need(hits.size()==1 and float(hits[0].normal_impulse_ns)>0.0 and float(hits[0].speed_mps)>=SPEED*.90,"Actual named target Jolt hit at at least 90 km/h with positive solver impulse")
	var active:Array[Dictionary]=[]
	var unique:Dictionary={}
	var first_frame:=-1;var last_tick:=-1;var physics_advanced:=0
	var peak_spin:=0.0;var least_factor:=1.0;var full:=0;var close:=0;var paired:=0;var pair_visible:=0;var min_ground:=INF
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		need(row.engine_process_frame==first_frame+row.frame,"Every actual process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:physics_advanced+=1
		last_tick=row.physics_tick
		unique[row.sha256]=true;peak_spin=maxf(peak_spin,Vector3(row.angular_velocity[0],row.angular_velocity[1],row.angular_velocity[2]).length())
		if row.impact_active:
			active.append(row);least_factor=minf(least_factor,row.time_factor);min_ground=minf(min_ground,row.camera_ground_clearance_m)
			if row.full_conservative_tire_frame:full+=1
			if row.tire_height_ratio>=.18 and row.tire_height_ratio<=.90 and row.camera_distance_m<=12.0:close+=1
			if row.impact_paired:paired+=1;pair_visible+=1 if row.target_framed and row.tire_center_framed else 0
	need(unique.size()>=N*.97 and physics_advanced>=N*.90,"Actual rendering and physical ticks must advance, not repeated/frozen images")
	need(active.size()>=112 and active.size()<=122,"Expected approximately four seconds of actual orbit at logical 30fps")
	need(full>=active.size()*.85 and close>=active.size()*.70 and min_ground>.30,"Close readable tire and ground-safe impact coverage")
	need(paired>0 and pair_visible>=paired*.80,"Actual contact pair must be visible during paired orbit")
	if not active.is_empty():
		var first:Array=active[0].relative_camera;var angle_max:=0.0
		for row in active:
			var q:Array=row.relative_camera;angle_max=maxf(angle_max,absf(Vector2(first[0],first[2]).angle_to(Vector2(q[0],q[2]))))
		need(angle_max>=1.0,"Actual camera must visibly orbit, not just follow distant subject")
	need(peak_spin>1.0 and least_factor<=.35 and not g.director.impact_cinematic.active and absf(g.director.impact_cinematic.elapsed-4.0)<.05 and is_equal_approx(Engine.time_scale,1.0),"Actual rolling spin, four seconds slow-motion and live-time recovery")
	_write_manifest()
	print("TRAILER TAKE ", "PASS" if errors.is_empty() else "REJECT", " frames=",rows.size()," orbit=",active.size()," full=",full," close=",close," hit=",hits)
	_exit(0 if errors.is_empty() else 1)
