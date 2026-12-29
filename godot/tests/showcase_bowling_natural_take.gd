extends SceneTree
## Actual natural release source ten-pin strike. No staged tire, camera,
## pins, scoring or time. Manual released C only; three separate takes.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
var g:TireTrials
var actor:RigidBody3D
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var view_name:=""
var actual_view:=0
var flags:Array[String]=[]
var route_only:=false
var candidate_review:=false
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var contacts:Array[Dictionary]=[]
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var event:Dictionary={}
var metrics:Dictionary={}
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func trace_rows()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var d=JSON.parse_string(l)
			if d is Dictionary:a.append(d)
	return a
func identity()->Dictionary:
	var pins:Dictionary={}
	for p:RigidBody3D in g.pins:pins[str(p.name)]=[pose(p),vec(p.linear_velocity),vec(p.angular_velocity)]
	return {"tire":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"score":g.bowling_score,"state":g.state,"shot_clock":g.shot_clock,"pins":pins}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"unpublished_candidate","public_media_eligible":false,"public_release_tag_verified":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/tire_bowling.tscn","world":"Actual source indoor bowling lane","tire":"default-source-bowling-tire","camera":view_name,"camera_type":view_name,"seed":0,"staged":false,"actual_source_launch":initial,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"fps":30,"frame_size":[1280,720],"frames":rows,"actual_direct_body_entered":contacts,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("BOWLING NATURAL ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func body_entered(body:Node)->void:
	if body is RigidBody3D and body in g.pins:contacts.append({"physics_tick":Engine.get_physics_frames(),"pin":str(body.name),"tire":str(actor.name),"actual_source":"RigidBody3D.body_entered","actual_tire_speed_mps":actor.linear_velocity.length()})
func projected_px(cam:Camera3D,body:Node3D)->float:
	var sz:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var valid:=0
	for child in body.get_children():
		if not child is CollisionShape3D or child.shape==null:continue
		var debug:Mesh=child.shape.get_debug_mesh()
		if debug==null:continue
		var bb:=debug.get_aabb()
		for i in 8:
			var p:Vector3=child.global_transform*bb.get_endpoint(i)
			if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:return 0.
			var uv:=cam.unproject_position(p)
			if not uv.is_finite():return 0.
			lo=lo.min(uv);hi=hi.max(uv);valid+=1
	if valid==0 or sz.y<=0.:return 0.
	var clipped:=Rect2(lo,hi-lo).intersection(Rect2(Vector2.ZERO,sz))
	return clipped.size.y/sz.y*720.
func read_frame(i:int)->bool:
	var cam:Camera3D=g.camera;var p:=actor.global_position;var pins:Array=[]
	var fit:=Fit.projected(cam,p,actor.global_basis,g.selected_radius(),g.selected_width())
	for j in g.pins.size():
		var pin:RigidBody3D=g.pins[j]
		var displacement:=pin.global_position.distance_to(g.pin_sites[j])
		var px:=projected_px(cam,pin);var moving:=pin.linear_velocity.length()>.3 or pin.angular_velocity.length()>.6
		pins.append({"id":str(pin.name),"position":vec(pin.global_position),"speed_mps":pin.linear_velocity.length(),"spin":vec(pin.angular_velocity),"displacement_m":displacement,"up_dot":pin.global_basis.y.dot(Vector3.UP),"height_px":px,"projected_moving":px>=12. and moving})
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera_choice":g.camera_choice,"actual_skate_active":g.skate.active,"actual_formation_active":g.formation.active,"source_state":g.state,"tire_position":vec(p),"tire_velocity":vec(actor.linear_velocity),"tire_speed_mps":actor.linear_velocity.length(),"full_tire":fit.full,"tire_height_ratio":fit.bounds.size.y,"actual_pins":pins,"score":g.bowling_score,"shot_clock":g.shot_clock},"lens_effects":LensObserver.read(cam,g.lens_fx,{})}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p raster"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual actual raw save"):return false
		r.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(r);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 150-frame route"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var three:=0;var five:=0;var target_view:=0;var pre:=0;var choice_frames:=0;var moving_ids:Dictionary={};var peak:=0.;var contact_ok:=false
	for row in rows:
		var o:Dictionary=row.observation;var moving:=0;var visible:=0
		if o.source_camera_choice==actual_view and is_equal_approx(row.time_scale,1.):choice_frames+=1
		peak=maxf(peak,o.tire_speed_mps)
		for p in o.actual_pins:
			if p.height_px>=12.:visible+=1
			if p.projected_moving:moving+=1;moving_ids[p.id]=true
		if moving>=3:three+=1
		if moving>=5:five+=1
		if visible>=6:target_view+=1
		if visible>=3 and o.full_tire and o.tire_position[0]<6.:pre+=1
	for c in contacts:
		if c.physics_tick>=lo and c.physics_tick<=hi:contact_ok=true
	for e in trace_rows():
		if e.physics_tick<lo or e.physics_tick>hi or e.event!="rigid_contact":continue
		var a:=str(e.data.body);var b:=str(e.data.other)
		if (a.begins_with("Tire_") and b.begins_with("Pin_")) or (b.begins_with("Tire_") and a.begins_with("Pin_")):
			event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":"rigid_contact"};break
	metrics={"actual_bowling_result":g.last_result,"three_projected_moving_pin_frames":three,"five_projected_moving_pin_frames":five,"six_projected_pin_frames":target_view,"visible_moving_unique_pins":moving_ids.keys(),"precontact_whole_tire_and_pins_frames":pre,"actual_manual_camera_frames":choice_frames,"actual_peak_tire_speed_mps":peak}
	var ok:=true
	ok=need(not event.is_empty() and contact_ok,"Actual natural direct tire/pin rigid contact in raw clip window") and ok
	ok=need(g.last_result.get("strike",false) and int(g.last_result.get("pins",0))==10,"Actual unchanged normal result ten-pin strike") and ok
	ok=need(choice_frames==N and target_view>=30 and pre>=3 and three>=12 and five>=5 and moving_ids.size()>=7,"Actual readable racket and multiple moving physical pins in selected camera") and ok
	ok=need(route_only or clock.complete(N),"Actual 600 tick raw capture clock") and ok
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a.begins_with("--showcase-view="):view_name=a.trim_prefix("--showcase-view=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a=="--candidate-review":candidate_review=true
		elif a.begins_with("--"):flags.append(a)
	actual_view=["skate","formation-drone","close-follow"].find(view_name)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or not candidate_review or actual_view<0 or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless"):quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/tire_bowling.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	if not need(g.state==TireTrials.State.AIM and g.pins.size()==10 and g.bowling_score==0 and g.choice.selected_id=="","Actual source default tire and opening rack"):finish(4);return
	for i in actual_view:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_key_input(key)
	g.power_slider.value=12.;g.angle_slider.value=0.;g.offset_slider.value=0.
	if not need(g.launch() and g.camera_choice==actual_view,"Actual legal manual 12m/s aimed release/source view"):finish(4);return
	actor=g.active_tire;actor.body_entered.connect(body_entered)
	initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"no_direct_body_mutation":true,"actual_power":g.power,"actual_aim":g.aim,"actual_offset":g.offset,"actual_source_rack_count":g.pins.size(),"actual_recordless":g.choice.recordless()}
	var acquired:=false
	for i in 120:
		await process_frame
		if actor.global_position.x>=0. and actor.linear_velocity.length()>5. and contacts.is_empty():acquired=true;break
	if not need(acquired,"Natural ongoing source approach before rack contact"):finish(4);return
	if not route_only:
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
	RenderingServer.render_loop_enabled=false
	for i in 360:
		if g.state==TireTrials.State.RESULT:break
		await process_frame
	g.trace.close();finish(0 if verify() else 1)
