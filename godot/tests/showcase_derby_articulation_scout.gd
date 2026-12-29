extends SceneTree
## Read-only natural route scout. Public launch and C only; no staged pose,
## target/score/constraint/velocity writes, no synthetic event or image.
const Fit=preload("res://scripts/impact_framing.gd")
const SOURCE="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
var g:AdvancedTireTrials
var out:=""
var view:=""
var source:=""
var trace_path:=""
var errors:Array[String]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func body_read(cam:Camera3D,b:RigidBody3D,center:Vector3,exclude:Array[RID])->Dictionary:
	var sz:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var full:=true;var count:=0
	for c in b.get_children():
		if not c is MeshInstance3D:continue
		var mesh_node:=c as MeshInstance3D
		var box:=mesh_node.get_aabb()
		for i in 8:
			var p:=mesh_node.to_global(box.get_endpoint(i))
			if cam.is_position_behind(p):full=false;continue
			var uv:=cam.unproject_position(p)/sz
			if not uv.is_finite():full=false;continue
			lo=lo.min(uv);hi=hi.max(uv);count+=1
	var readable:=full and count==8 and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945 and (hi.y-lo.y)*720.>=7.
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1,exclude)
	var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	return {"id":str(b.name),"pose":pose(b),"relative_to_tire":vec(b.global_position-center),"velocity":vec(b.linear_velocity),"angular":vec(b.angular_velocity),"frozen":b.freeze,"full_readable":readable,"static_line_clear":clear,"height_ratio":hi.y-lo.y if count==8 else 0.}
func finish(code:int,initial:Dictionary,rows:Array[Dictionary])->void:
	if is_instance_valid(g):g.trace.close()
	if DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("scout.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify({"source_commit":source,"source_availability":"unpublished_candidate","public_media_eligible":false,"editorial_accepted":false,"camera":view,"headless_route_only":true,"initial":initial,"rows":rows,"actual_result":g.last_result if is_instance_valid(g) else {},"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"errors":errors},"\t")+"\n")
	print("DERBY SCOUT ","COMPLETE" if code==0 and errors.is_empty() else "REJECT"," rows=",rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--showcase-view="):view=a.trim_prefix("--showcase-view=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	var choice_index:=( ["skate","formation-drone","close-follow"] as Array).find(view)
	if source!=SOURCE or choice_index<0 or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or DisplayServer.get_name()!="headless" or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/dizzy_derby.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 4:await physics_frame
	var rows:Array[Dictionary]=[];var initial:Dictionary={}
	if not need(g.state==AdvancedTireTrials.State.AIM and g.mode==AdvancedTireTrials.Mode.DERBY and g.stage==0 and g.choice.selected_id.is_empty(),"Actual source baseline calibrated Derby ready"):finish(4,initial,rows);return
	for i in choice_index:
		var k:=InputEventKey.new();k.keycode=KEY_C;k.pressed=true;g._unhandled_key_input(k)
	g.power_slider.value=9.;g.angle_slider.value=0.;g.offset_slider.value=0.
	if not need(g.launch() and g.camera_choice==choice_index and g.passenger.size()==7 and g.joints.size()==7,"Actual legal normal 9m/s release and seven rigid bodies/joints"):finish(4,initial,rows);return
	initial={"pose":pose(g.tire),"velocity":vec(g.tire.linear_velocity),"power":g.power,"aim":g.aim,"offset":g.offset,"body_count":g.passenger.size(),"joint_count":g.joints.size(),"no_direct_body_mutation":true,"radius":g._trial_radius(),"width":g._trial_width()}
	var exclude:Array[RID]=[g.tire.get_rid()]
	for b in g.passenger:exclude.append(b.get_rid())
	# One bounded natural full route only, source normal safety cutoff unchanged.
	for i in ceili(g.course_limit*30)+300:
		await process_frame
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		var tire:=g.tire;var cam:=g.camera;var p:=tire.global_position
		if not need(is_instance_valid(tire) and p.is_finite() and tire.linear_velocity.is_finite() and g.passenger.size()==7 and g.joints.size()==7,"Finite actual rig and all source joints"):break
		var frame:=Fit.projected(cam,p,tire.global_basis,g._trial_radius(),g._trial_width())
		var bodies:Array[Dictionary]=[]
		for b:RigidBody3D in g.passenger:bodies.append(body_read(cam,b,p,exclude))
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1,exclude)
		rows.append({"physics_tick":Engine.get_physics_frames(),"elapsed":g.elapsed,"tire_pose":pose(tire),"velocity":vec(tire.linear_velocity),"angular":vec(tire.angular_velocity),"camera_pose":pose(cam),"camera_fov":cam.fov,"source_camera_choice":g.camera_choice,"whole_tire":frame.full,"tire_height_ratio":frame.bounds.size.y,"tire_static_line_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"camera_clearance":cam.global_position.y-g._height(cam.global_position.x,cam.global_position.z),"aperture_side_alignment":absf((cam.global_position-p).normalized().dot(tire.global_basis.z.normalized())),"bodies":bodies,"spin_angle":g.spin_angle,"dizzy":g.dizzy,"distance_m":g.course_distance,"time_scale":Engine.time_scale})
	if not need(g.state==AdvancedTireTrials.State.RESULT and g.last_result.spins>=3 and g.last_result.distance_m>=150 and g.last_result.duration_s>=25,"Actual normal natural long course finished with real spin score"):finish(4,initial,rows);return
	finish(0,initial,rows)
