extends SceneTree
## Original public Creator placement + launch. No staged tire, target,
## camera pose, score, fracture or game state injection. QA-only observer.
const Receipt=preload("res://tests/showcase_action_release_receipt.gd")
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=120
const LAYOUT:Array[Vector3]=[Vector3(0,2,0),Vector3(0,6,.1),Vector3(1,10,-.1),Vector3(0,14,0),Vector3(3,19,0),Vector3(0,26,0)]
# Distinct legal user arrangement based on the observed original centerline
# shielding and negative-z travel, not a change to any game or camera rule.
const STAGGERED_V2:Array[Vector3]=[Vector3(0,2,.3),Vector3(0,3.6,-.7),Vector3(1,5.5,-1.2),Vector3(0,9,-1.5),Vector3(3,19,-2.6),Vector3(0,26,-3.1)]
var g:ChaosCreator
var actor:RigidBody3D
var out:=""
var trace_path:=""
var source:=""
var tag:=""
var receipt_path:=""
var receipt:Dictionary={}
var route_only:=false
var view:=1
var layout_recipe:="chain-v1"
var flags:Array[String]=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var direct:Array[Dictionary]=[]
var acquisition_rows:Array[Dictionary]=[]
var props_initial:Dictionary={}
var initial:Dictionary={}
var settings_values:Dictionary={}
var metrics:Dictionary={}
var event:Dictionary={}
var spec:Dictionary={}
var original_render:=true
var clock:=Clock.new()
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	if not ok:errors.append(label);printerr("FAIL "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func body_contact(b:Node)->void:
	if b is RigidBody3D and b.get_parent()==g.props:
		direct.append({"physics_tick":Engine.get_physics_frames(),"prop":str(b.name),"actual_speed_mps":actor.linear_velocity.length(),"source":"RigidBody3D.body_entered"})
func body_bounds(cam:Camera3D,b:RigidBody3D)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var good:=true;var points:=0
	var sz:=cam.get_viewport().get_visible_rect().size
	for child in b.get_children():
		if not child is CollisionShape3D or child.shape==null:continue
		var debug:Mesh=child.shape.get_debug_mesh()
		if debug==null:continue
		var box:=debug.get_aabb()
		for i in 8:
			var p:Vector3=child.to_global(box.get_endpoint(i))
			if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:good=false;continue
			var uv:=cam.unproject_position(p)/sz
			if not uv.is_finite():good=false;continue
			lo=lo.min(uv);hi=hi.max(uv);points+=1
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1,[actor.get_rid()])
	var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	return {"whole":good and points>0 and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945,"height_ratio":hi.y-lo.y if good and points>0 else 0.,"terrain_clear":clear}
func props_state()->Dictionary:
	var actual:Dictionary={}
	for p in g.props.get_children():
		if p is RigidBody3D:actual[str(p.name)]={"pose":pose(p),"velocity":vec(p.linear_velocity),"spin":vec(p.angular_velocity),"frozen":p.freeze,"kind":int(p.get_meta("prop_kind",-1))}
	return actual
func identity()->Dictionary:
	return {"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"props":props_state(),"hits":g.last_hits,"clock":g.run_time}
func trace_rows()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var d:Variant=JSON.parse_string(l)
			if d is Dictionary:a.append(d)
	return a
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:
			var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"released","public_release_tag_verified":not receipt.is_empty(),"release_receipt":receipt,"release_receipt_sha256":FileAccess.get_sha256(receipt_path),"public_media_eligible":false,"editorial_accepted":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","quality_actual":Receipt.quality(root,settings_values),"flags":flags,"scene":"res://scenes/chaos_creator.tscn","world":"Original Creator legal user layout","tire":"suv","camera":["Skate","Formation Drone","Chase"][view],"camera_type":["skate","formation-drone","close-follow"][view],"seed":62005,"staged":false,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"initial_spin":initial.get("spin",[]),"actual_source_launch":initial,"actual_initial_props":props_initial,"actual_direct_body_entered":direct,"actual_acquisition_rows":acquisition_rows,"fps":30,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty()}
			f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("CREATOR ACTUAL LEGAL CHAIN ","PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func read_frame(i:int)->bool:
	var cam:Camera3D=g.camera;var p:=actor.global_position
	var fit:=Fit.projected(cam,p,actor.global_basis,float(spec.radius),float(spec.width))
	var witness:Array[Dictionary]=[]
	for prop in g.props.get_children():
		if not prop is RigidBody3D:continue
		var b:RigidBody3D=prop;var k:=str(b.name);var bb:=body_bounds(cam,b)
		var prev:Array=props_initial[k].pose[0]
		var moved:=b.global_position.distance_to(Vector3(prev[0],prev[1],prev[2]))
		witness.append({"id":k,"kind":int(b.get_meta("prop_kind",-1)),"pose":pose(b),"velocity":vec(b.linear_velocity),"speed_mps":b.linear_velocity.length(),"displacement_m":moved,"frozen":b.freeze,"bounds":bb})
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1,[actor.get_rid()])
	var row:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera_choice":g.camera_choice,"actual_skate_active":g.skate.active,"actual_formation_active":g.formation.active,"running":g.running,"tire_pose":pose(actor),"tire_velocity":vec(actor.linear_velocity),"tire_spin":vec(actor.angular_velocity),"tire_speed_mps":actor.linear_velocity.length(),"tire_whole":fit.full,"tire_height_ratio":fit.bounds.size.y,"tire_terrain_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"camera_ground_clearance":cam.global_position.y-g.height_at(cam.global_position.x,cam.global_position.z),"props":witness,"actual_contacts":g.last_hits},"lens_effects":LensObserver.read(cam,g.lens_fx,{})}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p raster"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual raw PNG save"):return false
		row.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(row);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 120-frame take"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var named:Dictionary={};var first:=-1
	for e in trace_rows():
		if e.physics_tick<lo or e.physics_tick>hi or e.event!="sandbox_contact":continue
		for c in direct:
			if c.prop==e.data.prop and abs(int(c.physics_tick)-int(e.physics_tick))<=1:
				named[e.data.prop]=int(e.physics_tick)
				if first<0:first=int(e.physics_tick);event={"seq":int(e.seq),"physics_tick":first,"name":e.event}
	var whole:=0;var close:=0;var stable:=0;var pre:=0;var both:=0;var moving_ids:Dictionary={};var post:=0
	for row in rows:
		var o:Dictionary=row.observation
		var tire_ok:bool=o.tire_whole and o.tire_terrain_clear and o.camera_ground_clearance>.3
		whole+=int(tire_ok)
		close+=int(tire_ok and o.tire_height_ratio>=.09 and o.tire_height_ratio<=.8)
		stable+=int(o.running and o.source_camera_choice==view and (o.actual_skate_active if view==0 else (o.actual_formation_active if view==1 else not o.actual_formation_active)) and is_equal_approx(row.time_scale,1.))
		var visible:=0;var moving:=0
		for b in o.props:
			if b.frozen or not b.bounds.whole or not b.bounds.terrain_clear or b.bounds.height_ratio<.025:continue
			visible+=1
			if named.has(b.id) and row.physics_tick>=int(named[b.id]) and b.speed_mps>.5 and b.displacement_m>.10:moving+=1;moving_ids[b.id]=true
		if row.physics_tick<first and tire_ok and visible>=2:pre+=1
		if row.physics_tick>=first and tire_ok and moving>=2:both+=1
		if row.physics_tick>first and tire_ok and o.tire_speed_mps>2.0:post+=1
	var first_pos:Array=rows[0].observation.tire_pose[0];var end_pos:Array=rows[-1].observation.tire_pose[0]
	var travel:=Vector3(first_pos[0],first_pos[1],first_pos[2]).distance_to(Vector3(end_pos[0],end_pos[1],end_pos[2]))
	metrics={"actual_named_contacts":named.keys(),"actual_pre_pair_frames":pre,"actual_two_moving_prop_frames":both,"actual_visible_moving_ids":moving_ids.keys(),"actual_whole_tire_frames":whole,"actual_close_tire_frames":close,"actual_stable_camera_frames":stable,"actual_post_motion_frames":post,"actual_tire_travel_m":travel}
	var ok:=need(named.size()>=2 and first>=lo+24 and first<=lo+180 and pre>=6 and both>=8 and moving_ids.size()>=2,"Actual dual physical source contacts and readable chain reaction") 
	ok=need(whole>=91 and close>=72 and stable==N and post>=15 and travel>10.,"Actual stable public camera, whole subject and continued motion") and ok
	ok=need(not event.is_empty() and (route_only or clock.complete(N)),"Actual non-setup source event / native draw clock") and ok
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a.begins_with("--capture-release-receipt="):receipt_path=a.trim_prefix("--capture-release-receipt=")
		elif a.begins_with("--action-creator-camera="):view=int(a.trim_prefix("--action-creator-camera="))
		elif a.begins_with("--action-creator-layout="):layout_recipe=a.trim_prefix("--action-creator-layout=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a.begins_with("--"):flags.append(a)
	receipt=Receipt.read(receipt_path,source,tag)
	if receipt.is_empty() or layout_recipe not in ["chain-v1","staggered-v2"] or receipt.get("configuration",{}).get("recipe","chain-v1")!=layout_recipe or view not in [0,1,2] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or route_only!=(DisplayServer.get_name()=="headless") or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or "--dev-trial-tires" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/chaos_creator.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 5:await physics_frame
	if not need(g.choose_tire("suv") and g.layout.is_empty() and not g.running,"Actual recordless public Creator tire selection and empty layout"):finish(4);return
	# All locations are legal original Creator placements, before release.
	var selected_layout:Array[Vector3]=STAGGERED_V2 if layout_recipe=="staggered-v2" else LAYOUT
	for p in selected_layout:
		if not need(g.add_object(int(p.x),p.y,p.z),"Actual public Creator placement"):finish(4);return
	for i in 12:await physics_frame
	props_initial=props_state()
	spec=g.selected_spec();g.power=minf(10.,float(spec.max_launch_speed));g.heading=0.
	for i in view:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
		await process_frame
	var prelaunch_camera:Dictionary={"pose":pose(g.camera),"fov":g.camera.fov,"source_camera_choice":g.camera_choice,"actual_formation":g.formation.snapshot(),"actual_skate":g.skate.snapshot()}
	if not need(g.camera_choice==view and g.launch(),"Actual original public camera and legal trial release"):finish(4);return
	actor=g.tire;actor.body_entered.connect(body_contact)
	initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"power_mps":g.power,"heading_deg":g.heading,"layout":g.layout.duplicate(true),"layout_recipe":layout_recipe,"actual_tire_mass_kg":actor.mass,"no_camera_pose_write":true,"no_tire_pose_write":true,"no_target_write_after_launch":true,"actual_prelaunch_camera":prelaunch_camera}
	var acquired:=false
	for i in 30:
		await process_frame
		var fit:=Fit.projected(g.camera,actor.global_position,actor.global_basis,float(spec.radius),float(spec.width))
		# Observational only: include the genuine contact frame even when the
		# original acquisition exits without any captured gameplay frames.
		var bounds:Rect2=fit.bounds
		var cam:=g.camera
		var actual_viewport:=cam.get_viewport().get_visible_rect().size
		acquisition_rows.append({"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"source_camera_choice":g.camera_choice,"camera_pose":pose(cam),"camera_fov":cam.fov,"viewport":[actual_viewport.x,actual_viewport.y],"actual_formation":g.formation.snapshot(),"actual_skate":g.skate.snapshot(),"subject_pose":pose(actor),"subject_velocity":vec(actor.linear_velocity),"camera_distance_m":cam.global_position.distance_to(actor.global_position),"projection_valid":bool(fit.valid),"projection_full":bool(fit.full),"projected_bounds":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],"height_ratio":bounds.size.y,"source_running":g.running,"source_contacts":g.last_hits,"criteria":{"precontact":g.last_hits==0,"running":g.running,"full":bool(fit.full),"height_09_to_80":bounds.size.y>=.09 and bounds.size.y<=.8,"past_x_minus_5":actor.global_position.x>=-5.}})
		if g.last_hits>0:break
		if g.running and fit.full and fit.bounds.size.y>=.09 and fit.bounds.size.y<=.8 and actor.global_position.x>=-5.:
			acquired=true;break
	if not need(acquired,"Actual precontact source camera acquisition, no staged movement"):finish(4);return
	if not route_only:
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual paused capture clock"):finish(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and identity()==before,"Actual paused source-state invariant"):finish(4);return
		paused=false
	for i in N:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual native draw clock"):break
		if not read_frame(i):break
	g.trace.close();finish(0 if verify() else 1)
