extends SceneTree
## Source-only staged marketing take. Real authored dynamic crate, real game solver/ledger/fragment release.
## This is not a normal career run. No gameplay or camera production mutation after staged release.
const Runtime=preload("res://scripts/career_runtime.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const FPS:=30
const N:=150
const SPEED:=100.0/3.6
var g:Node3D
var output:=""
var source_sha:=""
var trace_path:=""
var tire_index:=11 # 205 kg Monster Truck: readable scale against physical timber fragments.
var target:DescentTarget
var target_id:=""
var target_start:=Vector3.ZERO
var staged_start:=Vector3.ZERO
var staged_velocity:=Vector3.ZERO
var staged_spin:=Vector3.ZERO
var fragment_refs:Dictionary={}
var fragment_initial:Dictionary={}
var fragment_motion:Dictionary={}
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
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
func _choose_crate()->Dictionary:
	var radius:float=g.effective_spec().radius
	var targets:Array[DescentTarget]=[]
	for node in g.world.targets.get_children():
		if node is DescentTarget and node.kind==0 and not node.broken and is_instance_valid(node.moving_body):targets.append(node)
	targets.sort_custom(func(a:DescentTarget,b:DescentTarget):return a.target_id<b.target_id)
	for item in targets:
		var body:RigidBody3D=item.moving_body
		var site:=body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
			var h:=deg_to_rad(heading);var dir:=Vector3(cos(h),0,sin(h))
			var start:=site-dir*(radius+8.0)
			start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,g.effective_spec(),h)
			if g.world.normal_at(start.x,start.z).y<.83:continue
			var clear_grade:=true
			for i in range(1,8):
				var sample:=start.lerp(site,float(i)/8.0)
				if g.world.normal_at(sample.x,sample.z).y<.78:clear_grade=false;break
			if not clear_grade:continue
			# Central physical line of sight must see this precise authored target, not a blocking hill/prop.
			var q:=PhysicsRayQueryParameters3D.create(start,site,3);q.exclude=[g.tire.get_rid()]
			var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or hit.collider!=body:continue
			return {"target":item,"heading_deg":heading,"start":start,"direction":dir}
	return {}
func _register_fragments()->void:
	var seq:ImpactCinematic=g.impact_cinematic
	if seq.trigger_id!=target_id:return
	for body in seq.bodies:
		if not is_instance_valid(body) or not body is RigidBody3D or body.get_parent()!=g.world.debris:continue
		var id:=str(body.get_instance_id())
		if fragment_refs.has(id):continue
		fragment_refs[id]=body;fragment_initial[id]=body.global_position
		fragment_motion[id]={"name":str(body.name),"mass_kg":body.mass,"first_position":LabTrace.vec(body.global_position),"first_velocity":LabTrace.vec(body.linear_velocity),"max_speed_mps":0.0,"max_displacement_m":0.0,"visible_frames":0,"projected_height_px_peak":0.0}
func _fragments(cam:Camera3D)->Array[Dictionary]:
	_register_fragments()
	var result:Array[Dictionary]=[]
	for id in fragment_refs:
		var body=fragment_refs[id]
		if not is_instance_valid(body):continue
		var p:Vector3=body.global_position;var speed:float=body.linear_velocity.length();var distance:float=p.distance_to(fragment_initial[id])
		var framed:=cam.is_position_in_frustum(p)
		var px:=0.0
		# Measured visual prominence from actual collision box envelope, not arbitrary synthetic particles.
		for c in body.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var box:BoxShape3D=c.shape
				var lo:=INF;var hi:=-INF
				for x:float in [-1.,1.]:
					for y:float in [-1.,1.]:
						for z:float in [-1.,1.]:
							var corner:Vector3=c.global_transform*(box.size*.5*Vector3(x,y,z))
							if not cam.is_position_behind(corner):
								var py:=cam.unproject_position(corner).y;lo=minf(lo,py);hi=maxf(hi,py)
				if is_finite(lo) and is_finite(hi):px=maxf(px,hi-lo)
		var witness:Dictionary=fragment_motion[id]
		witness.max_speed_mps=maxf(witness.max_speed_mps,speed);witness.max_displacement_m=maxf(witness.max_displacement_m,distance)
		if framed and px>=3.0:witness.visible_frames+=1
		witness.projected_height_px_peak=maxf(witness.projected_height_px_peak,px)
		result.append({"id":id,"position":LabTrace.vec(p),"velocity":LabTrace.vec(body.linear_velocity),"spin":LabTrace.vec(body.angular_velocity),"distance_from_first_m":distance,"framed":framed,"height_px":px})
	return result
func _snap(i:int)->void:
	var cam:DescentCamera=g.camera;var seq:ImpactCinematic=g.impact_cinematic;var p:Vector3=g.tire.global_position
	var fit:=Fit.projected(cam,p,g.tire.global_basis,capture_radius,capture_width);var box:Rect2=fit.bounds
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var path:=output.path_join("frame_%04d.png"%i)
	if im.save_png(path)!=OK:require(false,"PNG write failed %d"%i);return
	var frag:=_fragments(cam)
	var fx:Array=[]
	for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
		if burst is ImpactSpectacle and burst.get_child_count()>=3:
			var dust:CPUParticles3D=burst.get_child(0);var chips:CPUParticles3D=burst.get_child(1)
			fx.append({"dust_amount":dust.amount,"chips_amount":chips.amount,"age":burst.age,"position":LabTrace.vec(burst.global_position)})
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"game_time":g.time,"time_factor":Engine.time_scale,"tire":LabTrace.vec(p),"speed_mps":g.tire.linear_velocity.length(),"velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"camera":LabTrace.vec(cam.global_position),"camera_distance_m":cam.global_position.distance_to(p),"relative_camera":LabTrace.vec(cam.global_position-p),"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"camera_shot":cam.shot,"actual_tire_full":fit.full,"bounds":[box.position.x,box.position.y,box.size.x,box.size.y],"tire_height_ratio":box.size.y,"tire_center_framed":cam.is_position_in_frustum(p),"actual_target_broken":target.broken if is_instance_valid(target) else true,"target_initial_framed":cam.is_position_in_frustum(target_start),"impact_active":seq.active,"impact_elapsed":seq.elapsed,"impact_paired":seq.paired,"impact_id":seq.trigger_id,"focus":LabTrace.vec(seq.last_focus),"focal_mm":cam.lens.focal_mm,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"fragments":frag,"impact_spectacles":fx,"scene_lens_overlay_visible":is_instance_valid(g.lens_fx) and g.lens_fx.visible,"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(path)})
func _read_events()->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return events
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var record=JSON.parse_string(line)
		if record is Dictionary:events.append(record)
	return events
func _manifest(events:Array[Dictionary])->void:
	var rd:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"staged_not_natural":true,"staged_start":LabTrace.vec(staged_start),"staged_velocity":LabTrace.vec(staged_velocity),"staged_spin":LabTrace.vec(staged_spin),"actual_target_id":target_id,"target_initial":LabTrace.vec(target_start),"tire_id":capture_tire_id,"tire_mass_kg":capture_mass,"fps":FPS,"capture_start_engine_frame":capture_first_frame,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"actual_runtime_events":events,"fragment_witness":fragment_motion,"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f==null:require(false,"Manifest write failed");return
	f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--capture-tire-index="):tire_index=a.trim_prefix("--capture-tire-index=").to_int()
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if output.is_empty() or source_sha.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or not tire_index in [11,14] or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":finish(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	if not g._career_set_stage(0,Runtime.Progress.Mode.MASTERY):finish(3);return
	g._select_tire(tire_index);await ticks(6)
	if not g.career.read_only or g.state!="READY" or g.trace.file==null or g.tire.mass<200.0:finish(3);return
	capture_tire_id=g.career.selected_id;capture_mass=g.tire.mass;var spec:Dictionary=g.effective_spec();capture_radius=spec.radius;capture_width=spec.width
	if capture_tire_id!=Runtime.Progress.TIRE_IDS[tire_index]:finish(3);return
	var chosen:=_choose_crate()
	if chosen.is_empty():require(false,"No unobstructed actual authored dynamic crate approach");_manifest(_read_events());finish(4);return
	target=chosen.target;target_id=target.target_id;target_start=target.moving_body.global_position
	var direction:Vector3=chosen.direction;var heading:=deg_to_rad(float(chosen.heading_deg));staged_start=chosen.start
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11;g.slow_enabled=true;g.launch();await ticks(2)
	if g.state!="RUNNING" or g.stage_score!=0 or not g.career_hits.hits.is_empty():require(false,"Staged release must start with zero actual hits/score");_manifest(_read_events());finish(4);return
	staged_velocity=direction.slide(g.world.normal_at(staged_start.x,staged_start.z)).normalized()*SPEED
	g.tire.freeze=true;g.tire.global_position=staged_start;g.tire.rotation=Vector3(0,-heading,0)
	# Initialize tracking to the declared staged pose; no phantom distance or swept contact from the teleport.
	g.last_position=staged_start;g.last_x=staged_start.x
	# Actual target-only shape overlap guard at real staged tire transform (ground contact intentional).
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null:require(false,"Actual tire collision shape unavailable");_manifest(_read_events());finish(4);return
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=collider.shape;query.transform=collider.global_transform;query.collision_mask=2;query.exclude=[g.tire.get_rid()]
	if not g.world.get_world_3d().direct_space_state.intersect_shape(query,4).is_empty():require(false,"Actual staged tire overlaps authored prop");_manifest(_read_events());finish(4);return
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false
	g.camera.update_camera(.016,staged_start,staged_velocity,true,g.world)
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	paused=true;await process_frame
	need_fixed_delta(g.get_process_delta_time())
	if not errors.is_empty():_manifest(_read_events());finish(4);return
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=staged_velocity;staged_spin=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,capture_radius));g.tire.angular_velocity=staged_spin
	g.pre_contact_speed=SPEED;g.pre_contact_dir=staged_velocity.normalized();g.cinematic_clock_usec=Time.get_ticks_usec()
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames()
		await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	g.trace.close()
	var events:=_read_events();var hit:Dictionary={};var impact:Dictionary={};var release:Dictionary={}
	for row in events:
		var d:Dictionary=row.get("data",{})
		if d.get("target","")!=target_id:continue
		if row.event=="career_hit":hit=d
		if row.event=="career_moving_prop_impact" and d.get("direct",false) and impact.is_empty():impact=d
		if row.event=="career_moving_crate_release":release=d
	require(rows.size()==N,"Exactly 150 actual consecutive 720p frames")
	require(not hit.is_empty() and float(hit.get("speed_mps",0.0))>=SPEED*.90 and float(hit.get("evidence_ns",0.0))>0.0 and str(hit.get("evidence_type","")) in ["solver_manifold","solver_body_delta"],"Named actual solver contact >=90km/h with measured positive impulse")
	require(not impact.is_empty() and float(impact.get("source_mass_kg",0.0))==capture_mass and float(impact.get("impulse_ns",0.0))>0 and not release.is_empty() and int(release.get("pieces",0))>=3,"Named direct actual moving crate fractures into real physical panels")
	var visible_moving:=0
	for w:Dictionary in fragment_motion.values():
		if w.max_displacement_m>=.40 and w.max_speed_mps>=2.0 and w.visible_frames>=3 and w.projected_height_px_peak>=8.0:visible_moving+=1
	require(visible_moving>=3,"At least 3 independently tracked actually displaced physical panels visibly move in frame")
	var active:Array[Dictionary]=[];var unique:Dictionary={};var full:=0;var close:=0;var visible_fragments_frames:=0;var least:=1.0;var max_angle:=0.0;var first_frame:=-1;var last_tick:=-1;var advanced:=0;var min_ground:=INF
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		require(row.engine_process_frame==first_frame+row.frame,"Every process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:advanced+=1
		last_tick=row.physics_tick;unique[row.sha256]=true
		if not row.impact_active:continue
		active.append(row);least=minf(least,row.time_factor);min_ground=minf(min_ground,row.camera_ground_clearance_m)
		if row.actual_tire_full:full+=1
		if row.tire_height_ratio>=.18 and row.tire_height_ratio<=.90 and row.camera_distance_m<=12.0:close+=1
		var visible:=0
		for fragment:Dictionary in row.fragments:
			if fragment.framed and fragment.height_px>=8.0 and fragment.distance_from_first_m>.10:visible+=1
		if visible>=2 and row.tire_center_framed:visible_fragments_frames+=1
		var p0:Array=active[0].relative_camera;var pn:Array=row.relative_camera;max_angle=maxf(max_angle,absf(Vector2(p0[0],p0[2]).angle_to(Vector2(pn[0],pn[2]))))
	require(unique.size()>=N*.97 and advanced>=N*.90,"Distinct actual frames and physically advancing ticks")
	require(active.size()>=112 and active.size()<=122 and max_angle>=1.0 and least<=.35 and not g.impact_cinematic.active and absf(g.impact_cinematic.elapsed-4.0)<.05 and is_equal_approx(Engine.time_scale,1.0),"Actual moving four-second impact orbit and live-time recovery")
	require(full>=active.size()*.85 and close>=active.size()*.70 and visible_fragments_frames>=10 and min_ground>.30,"Close full tire and at least ten visually promising real fragment-pair frames, no terrain clipping")
	_manifest(events);print("DYNAMIC CRATE TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," target=",target_id," frames=",rows.size()," physical_panels_visible_moving=",visible_moving," visually_promising_frames=",visible_fragments_frames)
	finish(0 if errors.is_empty() else 1)
func need_fixed_delta(dt:float)->void:
	require(absf(dt-1.0/FPS)<.002,"Run with actual --fixed-fps 30 process delta")
