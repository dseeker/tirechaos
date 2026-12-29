extends SceneTree
## Native actual next-version Contact Side capture QA. No gameplay mutations.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const N:=150
const SOURCE="5d2bd918f4270afb64f2c724adaf7b6d992b057f"
var g:TireTrials
var first:RigidBody3D
var second:RigidBody3D
var first_end:Vector3
var out:=""
var view:=""
var source:=""
var trace_path:=""
var chosen:=-1
var arm:="positive"
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var capture_rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var contacts:Array[Dictionary]=[]
var initial:Dictionary={}
var first_result:Dictionary={}
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func second_entered(body:Node)->void:
	if body==first and is_instance_valid(second):
		contacts.append({"physics_tick":Engine.get_physics_frames(),"actual_source":"RigidBody3D.body_entered","first":str(first.name),"second":str(second.name),"first_velocity":vec(first.linear_velocity),"second_velocity":vec(second.linear_velocity),"first_pose":pose(first),"second_pose":pose(second)})
func stone(cam:Camera3D,b:RigidBody3D,exclude:Array[RID])->Dictionary:
	var sz:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var valid:=true
	# The Curling cylinder is horizontal, axle Y, unlike a rolling tire axle Z.
	# Sample the true oriented collision cylinder, avoiding a wrong vertical ring fit.
	var sh:CollisionShape3D
	for c in b.get_children():
		if c is CollisionShape3D and c.shape is CylinderShape3D:sh=c;break
	if sh==null:valid=false
	else:
		var shape:=sh.shape as CylinderShape3D
		for side:float in [-1.,1.]:
			for i in 32:
				var a:=TAU*float(i)/32.
				var p:=sh.to_global(Vector3(cos(a)*shape.radius,side*shape.height*.5,sin(a)*shape.radius))
				if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:valid=false;continue
				var uv:=cam.unproject_position(p)/sz
				if not uv.is_finite():valid=false;continue
				lo=lo.min(uv);hi=hi.max(uv)
	var full:=valid and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945
	var clear:=0
	for p in [b.global_position,b.global_position+Vector3.UP*g.selected_width()*.45]:
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1,exclude)
		if cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():clear+=1
	return {"id":str(b.name),"pose":pose(b),"velocity":vec(b.linear_velocity),"angular":vec(b.angular_velocity),"speed_mps":b.linear_velocity.length(),"frozen":b.freeze,"visible":b.visible,"full":full,"bounds_uv":[lo.x,lo.y,hi.x,hi.y] if valid else [],"width_ratio":hi.x-lo.x if valid else 0.,"height_ratio":hi.y-lo.y if valid else 0.,"static_clear_rays":clear}
func identity()->Dictionary:
	return {"first":pose(first),"second":pose(second),"first_velocity":vec(first.linear_velocity),"second_velocity":vec(second.linear_velocity),"first_angular":vec(first.angular_velocity),"second_angular":vec(second.angular_velocity),"first_sleeping":first.sleeping,"second_sleeping":second.sleeping,"first_frozen":first.freeze,"second_frozen":second.freeze,"score":g.curling_score.duplicate(),"source_state":g.state,"shot_clock":g.shot_clock}
func observe(exclude:Array[RID])->Dictionary:
	var cam:=g.camera
	return {"physics_tick":Engine.get_physics_frames(),"source_camera_choice":g.camera_choice,"source_state":g.state,"actual_contact_side_initialized":g.contact_side.initialized,"actual_contact_pair_latched":g.contact_side.active_id==second.get_instance_id() and g.contact_side.target_id==first.get_instance_id(),"camera_pose":pose(cam),"camera_fov":cam.fov,"camera_height_m":cam.global_position.y,"first":stone(cam,first,exclude),"second":stone(cam,second,exclude),"first_displacement_m":first.global_position.distance_to(first_end),"stone_separation_m":first.global_position.distance_to(second.global_position),"shot_clock":g.shot_clock,"scores":g.curling_score.duplicate(),"time_scale":Engine.time_scale}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	if DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("capture.json"),FileAccess.WRITE)
		var q:Dictionary={"format":1,"source_commit":source,"source_availability":"next_version_source_candidate","release_tag":"next-version-unassigned","public_media_eligible":false,"editorial_accepted":false,"camera":"CONTACT SIDE","camera_type":"contact-side","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"scene":"res://scenes/tire_curling.tscn","world":"Actual source indoor Curling ice lane","staged":false,"fps":30,"frame_size":[1280,720],"initial":initial,"actual_first_result":first_result,"actual_second_result":g.last_result if is_instance_valid(g) else {},"rows":rows,"frames":capture_rows,"actual_second_body_entered":contacts,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(capture_rows),"diagnostics":{"errors":errors,"actual_capture_clock":clock.snapshot()},"technical_gate_passed":code==0 and errors.is_empty()}
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("CURLING CONTACT SIDE NATIVE ","COMPLETE" if code==0 and errors.is_empty() else "REJECT"," rows=",rows.size()," captures=",capture_rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--showcase-view="):view=a.trim_prefix("--showcase-view=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	chosen=3
	if source!=SOURCE or view!="contact-side-review" or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/tire_curling.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	if not need(g.state==TireTrials.State.AIM and g.mode==TireTrials.Mode.CURLING and g.player==0 and g.stones.is_empty() and g.choice.selected_id.is_empty() and g.contact_side_requested==(arm=="positive"),"Actual baseline opening and latched default/positive/negative policy"):finish(4);return
	g.power_slider.value=6.5;g.angle_slider.value=0.;g.offset_slider.value=0.
	if not need(g.launch(),"Actual normal player A opening release"):finish(4);return
	first=g.active_tire
	for i in 4200:
		await physics_frame
		if g.state==TireTrials.State.RESULT:break
	if not need(g.state==TireTrials.State.RESULT and first.visible and not first.freeze and first.position.x>TireTrials.START_X+5. and g.curling_score[0]==TireTrials.curling_ring_score(Vector2(first.position.x-TireTrials.TARGET_X,first.position.z).length()),"Actual settled/live opening stone and score from physical position"):finish(4);return
	first_end=first.global_position;first_result=g.last_result.duplicate(true)
	g.advance()
	for i in 3:await physics_frame
	if not need(g.state==TireTrials.State.AIM and g.player==1 and g.stones.size()==1 and g.stones[0]==first and first.global_position==first_end,"Actual player B inherits unchanged previous live stone"):finish(4);return
	for i in 3:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_key_input(key)
	g.power_slider.value=8.;g.angle_slider.value=0.;g.offset_slider.value=0.
	if not need(g.launch() and g.camera_choice==chosen and g.stones.size()==2,"Actual normal player B second 8m/s legal release"):finish(4);return
	second=g.active_tire;second.body_entered.connect(second_entered)
	initial={"first_end":vec(first_end),"second_pose":pose(second),"second_velocity":vec(second.linear_velocity),"actual_first_power":6.5,"actual_second_power":g.power,"aim":g.aim,"offset":g.offset,"no_direct_body_mutation":true,"actual_stones":g.stones.size(),"radius":g.selected_radius(),"width":g.selected_width()}
	var exclude:Array[RID]=[first.get_rid(),second.get_rid()]
	# Exact approved headless natural window begins with rolling source row20.
	# Observe actual preceding 20 process frames; no synthetic replay or seek.
	for i in 20:
		await process_frame
		if not need(g.state==TireTrials.State.ROLLING and contacts.is_empty(),"Actual genuine precontact rolling source before capture"):finish(4);return
		rows.append(observe(exclude))
	var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
	if not need(clock.begin(),"Actual paused native capture clock"):finish(4);return
	for i in Clock.WARM_LIMIT:
		await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
		if clock.ready():break
	if not need(clock.ready() and identity()==before,"Actual paused warmup leaves real pair unchanged"):finish(4);return
	paused=false
	for i in N:
		await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
		if not need(clock.complete_frame(witness,false),"Actual 30fps draw and 120Hz source step"):finish(4);return
		if not need(g.state==(TireTrials.State.RESULT if i==N-1 else TireTrials.State.ROLLING),"Real natural result only on final already-awaited capture frame"):finish(4);return
		var row:=observe(exclude);rows.append(row.duplicate(true))
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual native source 720p framebuffer"):finish(4);return
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual raw PNG saved"):finish(4);return
		row.merge({"index":i,"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives,"lens_effects":LensObserver.read(g.camera,g.lens_fx,{})})
		capture_rows.append(row)
	if not need(g.state==TireTrials.State.RESULT and g.stones.size()==2 and first.global_position.distance_to(first_end)>.25 and g.curling_score==g._calculate_curling_scores() and clock.complete(N),"Actual natural result and complete real native frame clock"):finish(4);return
	finish(0)
