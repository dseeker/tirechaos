extends SceneTree
## Exact released true-scale natural giant route, original public C2/C3.
## No tire pose, velocity, target, time-scale or camera transform write.
## Genuine actual source event plus independent solver landing required.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
const Receipt=preload("res://tests/showcase_action_release_receipt.gd")
const SOURCE_FIXED_SUN:=Vector3(-.4309924252,.6815694166,.5913616997)
var g:Node3D
var actor:TireDeformableBody
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var route_only:=false
var receipt_path:=""
var receipt:Dictionary={}
var view_choice:=2
var heading:=90.0
var launch_power:=4.0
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
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"released","public_media_eligible":false,"public_release_tag_verified":not receipt.is_empty(),"release_receipt":receipt,"release_receipt_sha256":FileAccess.get_sha256(receipt_path),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"quality_actual":Receipt.quality(root,settings_values),"flags":flags,"scene":"res://scenes/everest_nextgen_stage.tscn","world":"Everest source-measured DEM","tire":"ultra_mining_truck","camera":"Human-eye descent" if view_choice==2 else "Skate Cam","camera_type":"close-follow" if view_choice==2 else "skate","seed":62003,"staged":false,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"initial_spin":initial.get("spin",[]),"actual_source_launch":initial,"actual_acquisition_rows":acquisition_rows,"actual_sun":actual_sun,"fps":30,"frame_size":[1280,720],"frames":rows,"actual_solver_terrain_contact_ticks":contact_rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("EVEREST NATURAL PUBLIC CAMERA ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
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
		if o.source_camera==("DESCENT" if view_choice==2 else "SKATE CAM") and o.manual_view==view_choice and not o.formation_active and o.camera_ground_clearance_m>.3 and is_equal_approx(row.time_scale,1.):stable+=1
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
		if e.physics_tick<lo or e.physics_tick>hi or e.event not in ["physical_target_hit","snow_avalanche_release"]:continue
		if e.data is Dictionary and not e.data.is_empty():event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":e.event};break
	metrics={"actual_vertical_drop_m":float(rows[0].observation.position[1])-min_y,"airborne_falling_frames":air,"actual_ground_landing_contact_ticks":contact_count,"first_actual_surface_contact_tick":first_contact_tick,"peak_ground_impact_impulse_ns":max_impulse,"actual_whole_clear_frames":whole,"actual_close_subject_frames":close,"actual_side_angle_frames":side,"public_camera_stable_frames":stable,"actual_near_surface_ray_frames":foreground,"geometric_lit_near_source_frames":lit_foreground,"peak_speed_mps":peak,"maximum_actual_air_clearance_m":maximum_air,"actual_path_m":float(rows[-1].observation.path_m)-float(rows[0].observation.path_m)}
	var ok:=true
	ok=need(stable==N and whole>=113 and close>=90 and side>=45,"Actual continuous readable released public C2/C3 camera") and ok
	ok=need(metrics.actual_vertical_drop_m>40. and air>=34 and peak>=27.78 and metrics.actual_path_m>100.,"Actual substantial high-speed measured cliff fall") and ok
	ok=need(foreground>=30 and lit_foreground>=20 and contact_count>0 and max_impulse>0.0,"Actual nearby terrain rays with lit source-facing normals plus real landing manifold") and ok
	ok=need(not event.is_empty() and (route_only or clock.complete(N)),"Actual non-setup source hit/slab trace plus 150 postdraw cadence") and ok
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a.begins_with("--capture-release-receipt="):receipt_path=a.trim_prefix("--capture-release-receipt=")
		elif a.begins_with("--action-everest-camera="):view_choice=int(a.trim_prefix("--action-everest-camera="))
		elif a.begins_with("--action-everest-heading="):heading=float(a.trim_prefix("--action-everest-heading="))
		elif a.begins_with("--action-everest-power="):launch_power=float(a.trim_prefix("--action-everest-power="))
		elif a.begins_with("--"):flags.append(a)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or view_choice not in [2,3] or heading not in [0.,90.,270.,330.] or launch_power not in [.5,4.] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--persistent-geographic-wide" in flags or "--true-scale-everest" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	receipt=Receipt.read(receipt_path,source,tag)
	if receipt.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	var p:=CareerProgress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,5000,6000];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="ultra_mining_truck";p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,CareerProgress.Mode.MASTERY,true);await ticks(6)
	if not need(g.state=="READY" and g.career.read_only and g.selected_tire_id=="ultra_mining_truck" and is_equal_approx(g.tire.mass,4700.) and g.stage_score==0 and g.hit_ids.is_empty() and not p.records.has("mastery:everest:ultra_mining_truck"),"Actual prior-history eligibility only, ultra giant READY"):finish(4);return
	# Original actual public C cycle before legal launch; no camera pose writes.
	for i in view_choice:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._input(key)
		await process_frame
	if not need(g.director.manual_view==view_choice and g.launch(launch_power,heading) and is_equal_approx(g.power,launch_power),"Actual original C2/C3 and legal natural geographic release"):finish(4);return
	actor=g.tire;var radius:float=g.radius
	initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"legal_launch_mps":launch_power,"legal_heading_deg":heading,"actual_tire_mass_kg":actor.mass,"no_camera_pose_write":true,"no_target_write":true,"no_tire_pose_write":true}
	# Bounded one natural route acquisition at actual ongoing airborne fall.
	var acquired:=false
	for i in 2400:
		await process_frame
		if g.state!="RUNNING" or not is_instance_valid(actor):break
		var cam:Camera3D=g.director;var fit:=Fit.projected(cam,actor.global_position,actor.global_basis,radius,float(g.spec.width))
		var axle_y:=absf(actor.global_basis.z.normalized().y)
		var extent:=radius*sqrt(maxf(0.,1.-axle_y*axle_y))+float(g.spec.width)*.5*axle_y
		var clearance:float=actor.global_position.y-g.world.height(actor.global_position.x,actor.global_position.z)-extent
		acquisition_rows.append({"index":i,"physics_tick":Engine.get_physics_frames(),"manual_view":g.director.manual_view,"camera":EverestScaleDirector.NAMES[g.director.view],"subject_pose":pose(actor),"camera_pose":pose(cam),"camera_fov":cam.fov,"basis_full":fit.full,"height_ratio":fit.bounds.size.y,"actual_speed_mps":actor.linear_velocity.length(),"actual_source_clearance_m":clearance})
		if g.director.manual_view==view_choice and not g.director.formation.active and clearance>8. and actor.linear_velocity.y < -5. and fit.full and fit.bounds.size.y>=.09 and fit.bounds.size.y<=.8 and actor.linear_velocity.length()>=27.78:
			acquired=true;break
	if not need(acquired,"Actual natural giant high-speed airborne readable source camera acquisition, no staged movement"):finish(4);return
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
