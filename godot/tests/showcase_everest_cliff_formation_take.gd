extends SceneTree
## Actual released Formation Drone on measured terrain. QA-only initial
## tire transform/velocity/spin staging. No persistent Cliff Tracker feature,
## camera writes, artificial landing, target changes, or runtime asset edits.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
const STAGED_P:=Vector3(-150.,3646.,-180.)
const STAGED_V:=Vector3(-35.,-15.,0.)
const SOURCE_FIXED_SUN:=Vector3(-.4309924252,.6815694166,.5913616997)
var g:Node3D
var actor:TireDeformableBody
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var route_only:=false
var candidate_review:=false
var flags:Array[String]=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var contact_rows:Array[Dictionary]=[]
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var event:Dictionary={}
var metrics:Dictionary={}
var actual_sun:Dictionary={}
var observe_contacts:=false
var acquisition_rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func ticks(n:int)->void:
	for i in n:await physics_frame
func trace_rows()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var d=JSON.parse_string(l)
			if d is Dictionary:a.append(d)
	return a
func identity()->Dictionary:
	return {"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"score":g.stage_score,"path":g.path_length,"hits":g.hit_ids.keys(),"elapsed":g.elapsed}
func finish(code:int)->void:
	observe_contacts=false
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"unpublished_candidate","public_media_eligible":false,"public_release_tag_verified":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/everest_nextgen_stage.tscn","world":"Everest source-measured DEM","tire":"monster_truck","camera":"Formation Drone","camera_type":"formation-drone","seed":62002,"staged":true,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"initial_spin":initial.get("spin",[]),"staged_witness":initial,"actual_acquisition_rows":acquisition_rows,"actual_sun":actual_sun,"fps":30,"frame_size":[1280,720],"frames":rows,"actual_solver_terrain_contact_ticks":contact_rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("EVEREST CLIFF FORMATION ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func contact_tick()->void:
	if not observe_contacts or not is_instance_valid(actor):return
	var actual:Array=[]
	for m:Dictionary in actor.surface_manifolds:
		if m.collider in g.world.fine.values() and m.impulse>0.00001:
			actual.append({"actual_terrain":str(m.collider.name),"point":vec(m.point),"incoming":vec(m.incoming),"velocity":vec(m.velocity),"impulse_ns":m.impulse,"slip_mps":m.slip})
	if not actual.is_empty():
		contact_rows.append({"physics_tick":Engine.get_physics_frames(),"position":vec(actor.global_position),"actual_manifolds":actual})
func terrain_sensor(cam:Camera3D)->Array:
	var result:Array=[]
	var size:=cam.get_viewport().get_visible_rect().size
	for x:float in [.15,.5,.85]:
		for y:float in [.2,.5,.8]:
			var px:=size*Vector2(x,y)
			var origin:=cam.project_ray_origin(px);var direction:=cam.project_ray_normal(px)
			var q:=PhysicsRayQueryParameters3D.create(origin,origin+direction*2000.,1,[actor.get_rid()])
			var h:=cam.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty() and h.collider in g.world.fine.values():
				result.append({"uv":[x,y],"source_collider":str(h.collider.name),"point":vec(h.position),"normal":vec(h.normal),"fixed_source_sun_dot":h.normal.dot(SOURCE_FIXED_SUN),"distance_m":origin.distance_to(h.position)})
	return result
func read_frame(i:int)->bool:
	var cam:Camera3D=g.director;var p:=actor.global_position;var r:float=g.radius
	var fit:=Fit.projected(cam,p,actor.global_basis,r,float(g.spec.width))
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1|2|4,[actor.get_rid()])
	var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var axis_y:=absf(actor.global_basis.z.normalized().y)
	var extent:=r*sqrt(maxf(0.,1.-axis_y*axis_y))+float(g.spec.width)*.5*axis_y
	var v:=actor.linear_velocity;var view:=cam.global_position-p
	var side_dot:=absf(Vector3(v.x,0.,v.z).normalized().dot(Vector3(view.x,0.,view.z).normalized()))
	var r0:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera":EverestScaleDirector.NAMES[g.director.view],"manual_view":g.director.manual_view,"formation_active":g.director.formation.active,"position":vec(p),"velocity":vec(v),"speed_mps":v.length(),"spin":vec(actor.angular_velocity),"axle_tilt":axis_y,"tire_clearance_m":p.y-g.world.height(p.x,p.z)-extent,"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"camera_side_dot":side_dot,"terrain_sensor":terrain_sensor(cam),"full":fit.full,"height_ratio":fit.bounds.size.y,"line_clear":clear,"path_m":g.path_length,"score":g.stage_score,"hits":g.hit_ids.keys()},"lens_effects":LensObserver.read(cam,g.lens_fx,g.director.optic.snapshot())}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p raster"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual raw frame save"):return false
		r0.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(r0);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 150-frame route"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var air:=0;var close:=0;var whole:=0;var side:=0;var stable:=0;var foreground:=0;var lit_foreground:=0;var min_y:float=rows[0].observation.position[1];var peak:=0.;var contact_count:=0;var first_contact_tick:=-1;var max_impulse:=0.;var maximum_air:=0.
	for row in rows:
		var o:Dictionary=row.observation
		min_y=minf(min_y,o.position[1]);peak=maxf(peak,o.speed_mps);maximum_air=maxf(maximum_air,o.tire_clearance_m)
		if o.tire_clearance_m>5. and o.velocity[1]<-5.:air+=1
		if o.full and o.line_clear:whole+=1
		if o.height_ratio>=.09 and o.height_ratio<=.8:close+=1
		if o.camera_side_dot<=.65:side+=1
		if o.source_camera=="FORMATION DRONE" and o.manual_view==1 and o.formation_active and o.camera_ground_clearance_m>.3 and is_equal_approx(row.time_scale,1.):stable+=1
		for h in o.terrain_sensor:
			if h.distance_m<=100.:foreground+=1;break
		for h in o.terrain_sensor:
			if h.distance_m<=100. and h.fixed_source_sun_dot>=.35:lit_foreground+=1;break
	for c in contact_rows:
		if c.physics_tick<lo or c.physics_tick>hi:continue
		if first_contact_tick<0:first_contact_tick=c.physics_tick
		contact_count+=1
		for m in c.actual_manifolds:max_impulse=maxf(max_impulse,m.impulse_ns)
	for e in trace_rows():
		if e.physics_tick<lo or e.physics_tick>hi or e.event!="sample":continue
		var v:Array=e.data.velocity
		if Vector3(v[0],v[1],v[2]).length()>=27.78 and e.data.director.get("camera","")=="FORMATION DRONE":
			event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":"sample"};break
	metrics={"actual_vertical_drop_m":float(rows[0].observation.position[1])-min_y,"airborne_falling_frames":air,"actual_ground_landing_contact_ticks":contact_count,"first_actual_surface_contact_tick":first_contact_tick,"peak_ground_impact_impulse_ns":max_impulse,"actual_whole_clear_frames":whole,"actual_close_subject_frames":close,"actual_side_angle_frames":side,"formation_stable_frames":stable,"actual_near_surface_ray_frames":foreground,"geometric_lit_near_source_frames":lit_foreground,"peak_speed_mps":peak,"maximum_actual_air_clearance_m":maximum_air,"actual_path_m":float(rows[-1].observation.path_m)-float(rows[0].observation.path_m)}
	var ok:=true
	ok=need(stable==N and whole>=113 and close>=90 and side>=45,"Actual continuous readable released side-changing Formation camera") and ok
	ok=need(metrics.actual_vertical_drop_m>40. and air>=34 and peak>=27.78 and metrics.actual_path_m>100.,"Actual substantial high-speed measured cliff fall") and ok
	ok=need(foreground>=30 and lit_foreground>=20 and contact_count>0 and max_impulse>0.0,"Actual nearby terrain rays with lit source-facing normals plus real landing manifold") and ok
	ok=need(not event.is_empty() and (route_only or clock.complete(N)),"Actual released movement trace and 150 postdraw cadence") and ok
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a=="--candidate-review":candidate_review=true
		elif a.begins_with("--"):flags.append(a)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or not candidate_review or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--persistent-geographic-wide" in flags or "--true-scale-everest" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	var p:=CareerProgress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,5000,6000];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="monster_truck";p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,CareerProgress.Mode.MASTERY,true);await ticks(6)
	if not need(g.state=="READY" and g.career.read_only and g.selected_tire_id=="monster_truck" and g.launch(8.,270.),"Actual eligible read-only legal geographic launch"):finish(4);return
	actor=g.tire;var radius:float=g.radius
	var screen:Array=[];var minimum:=INF
	for i in 7:
		var t:=float(i)*.5;var q:=STAGED_P+STAGED_V*t+Vector3.DOWN*(.5*9.82*t*t);var clear:float=q.y-g.world.height(q.x,q.z)-radius
		minimum=minf(minimum,clear);screen.append([t,clear])
	if not need(minimum>5. and g.stage_score==0 and g.hit_ids.is_empty(),"Actual DEM screened disclosed airborne start before real descent"):finish(4);return
	var basis:=Basis(Vector3.LEFT,deg_to_rad(13.))*Basis(Vector3.UP,PI)
	var spin:=basis.z*(-CareerLaunchProfile.launch_spin(35.,radius))+Vector3.LEFT*3.+Vector3.UP*1.2
	actor.freeze=true;actor.global_transform=Transform3D(basis,STAGED_P);g.last_position=STAGED_P
	g.world.request_chunks(STAGED_P,STAGED_V);g.targets.sync(STAGED_P);g.director.start_measurement(actor)
	actor.freeze=false;actor.linear_velocity=STAGED_V;actor.angular_velocity=spin;actor.sleeping=false
	initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"screen_gravity_only_not_actual_motion":screen,"actual_source_dem":"res://assets/elevation/everest/everest_dem_30m.tres","no_camera_pose_write":true,"no_target_write":true,"previous_route_rejected":true}
	# Actual public C chooses normal released Formation. Let the existing
	# automatic initial follow run only two real process frames at the displaced tire, then allow up to 75 actual process frames of released Formation convergence. The prior 18-frame acquisition was physically too short; no framing or landing gate is relaxed.
	for i in 2:await process_frame
	var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._input(key)
	var acquired:=false
	for i in 75:
		await process_frame
		var cam:Camera3D=g.director;var fit:=Fit.projected(cam,actor.global_position,actor.global_basis,radius,float(g.spec.width))
		acquisition_rows.append({"index":i,"physics_tick":Engine.get_physics_frames(),"manual_view":g.director.manual_view,"camera":EverestScaleDirector.NAMES[g.director.view],"camera_pose":pose(cam),"camera_fov":cam.fov,"subject_pose":pose(actor),"basis_full":fit.full,"height_ratio":fit.bounds.size.y,"actual_speed_mps":actor.linear_velocity.length(),"actual_source_camera_distance_m":cam.global_position.distance_to(actor.global_position),"actual_source_clearance_m":actor.global_position.y-g.world.height(actor.global_position.x,actor.global_position.z)-radius})
		if g.director.manual_view==1 and g.director.formation.active and fit.full and fit.bounds.size.y>=.09 and fit.bounds.size.y<=.8 and actor.linear_velocity.length()>=27.78:acquired=true;break
	if not need(acquired,"Actual normal public Formation acquired readable high-speed falling subject"):finish(4);return
	if not route_only:
		var sun:DirectionalLight3D
		for node in g.get_children():
			if node is DirectionalLight3D:sun=node;break
		if not need(is_instance_valid(sun),"Actual released direct scene solar source"):finish(4);return
		actual_sun={"node":str(g.get_path_to(sun)),"direction":vec(sun.global_basis.z),"lux":sun.light_intensity_lux,"shadow_contact":sun.shadow_contact_shadows_allow,"angular_distance":sun.light_angular_distance,"fixed_source_direction_alignment":sun.global_basis.z.dot(SOURCE_FIXED_SUN)}
		if not need(actual_sun.fixed_source_direction_alignment>.99,"Actual native solar direction matches fixed source geometry screen"):finish(4);return
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual paused capture clock"):finish(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and identity()==before,"Actual paused source-state invariant"):finish(4);return
		paused=false
	physics_frame.connect(contact_tick);observe_contacts=true
	for i in N:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual native draw clock"):break
		if not read_frame(i):break
	g.trace.close();finish(0 if verify() else 1)
