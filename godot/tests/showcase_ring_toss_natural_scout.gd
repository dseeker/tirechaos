extends SceneTree
## Exact current ordinary ring throw; no body/target/score/camera pose staging.
## Real public C views, source flight/hold/settle, physical bore stays open.
const SOURCE="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
const N:=90
var g:AdvancedTireTrials
var out:="";var source:="";var trace_path:="";var view:=""
var errors:Array[String]=[];var rows:Array[Dictionary]=[];var initial:Dictionary={}
var contacts:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func entered(body:Node)->void:
	if body==g.pole:contacts.append({"physics_tick":Engine.get_physics_frames(),"source":"RigidBody3D.body_entered","actual_pole":str(body.name)})
func measure(cam:Camera3D,body:Node3D,exclude:Array[RID])->Dictionary:
	var size:=cam.get_viewport().get_visible_rect().size;var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var valid:=true;var points:=0
	for c in body.get_children():
		if not c is CollisionShape3D or c.shape==null:continue
		var mesh:Mesh=c.shape.get_debug_mesh()
		if mesh==null:continue
		var box:=mesh.get_aabb()
		for i in 8:
			var p:Vector3=c.to_global(box.get_endpoint(i))
			if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:valid=false;continue
			var uv:=cam.unproject_position(p)/size
			if not uv.is_finite():valid=false;continue
			lo=lo.min(uv);hi=hi.max(uv);points+=1
	var full:=valid and points>0 and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945
	var point:=body.global_position+(Vector3.UP*.2 if body==g.pole else Vector3.ZERO)
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,point,1,exclude)
	var actual:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	return {"whole":full,"static_line_clear":actual.is_empty(),"height_ratio":hi.y-lo.y if valid and points>0 else 0.,"width_ratio":hi.x-lo.x if valid and points>0 else 0.,"actual_collider_points":points}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	if DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("scout.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify({"source_commit":source,"release_tag":"v0.4.6-preview","public_media_eligible":false,"editorial_accepted":false,"camera":view,"headless_route_only":true,"staged":false,"initial":initial,"rows":rows,"actual_optional_pole_contacts":contacts,"actual_result":g.last_result if is_instance_valid(g) else {},"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"errors":errors},"\t")+"\n")
	print("RING TOSS NATURAL SCOUT ","COMPLETE" if code==0 and errors.is_empty() else "REJECT"," rows=",rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--showcase-view="):view=a.trim_prefix("--showcase-view=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	var chosen:=["skate","formation-drone","close-follow"].find(view)
	if source!=SOURCE or chosen<0 or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or DisplayServer.get_name()!="headless" or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/ring_toss.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 4:await physics_frame
	if not need(g.state==AdvancedTireTrials.State.AIM and g.mode==AdvancedTireTrials.Mode.RING and g.stage==0 and g.choice.selected_id.is_empty() and g.pole is AnimatableBody3D,"Actual current calibrated physical open ring and pole ready"):finish(4);return
	for i in chosen:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_key_input(key)
	g.power_slider.value=10.75;g.angle_slider.value=0.;g.extra_slider.value=55.;g.offset_slider.value=0.
	if not need(g.launch() and g.camera_choice==chosen,"Actual ordinary registered 10.75m/s loft55 legal throw and public camera"):finish(4);return
	var tire:=g.tire;tire.body_entered.connect(entered)
	var count:=0
	for c in tire.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:count+=1
	if not need(count==24 and tire.axis_lock_angular_x and tire.axis_lock_angular_z,"Actual compound 24-wall open bore and source stabilization"):finish(4);return
	initial={"pose":pose(tire),"velocity":vec(tire.linear_velocity),"actual_power":g.power,"aim":g.aim,"pitch":g.pitch,"offset":g.offset,"actual_open_wall_count":count,"radius":g._trial_radius(),"width":g._trial_width(),"no_direct_body_mutation":true,"actual_source_pole_pose":pose(g.pole),"source_target_radius":g.pole_target_radius}
	var exclude:Array[RID]=[tire.get_rid(),g.pole.get_rid()]
	# Exactly the same actual source process frames from ordinary release,
	# through naturally settled result. The normal visible game result remains
	# on screen until the player advances; no extra force, score or pose write.
	for i in N:
		await process_frame
		if not need(g.state in [AdvancedTireTrials.State.RUNNING,AdvancedTireTrials.State.RESULT] and tire.global_position.is_finite() and tire.linear_velocity.is_finite(),"Finite actual airborne-to-result sequence"):break
		var cam:=g.camera;var p:=tire.global_position;var pole:=g.pole.global_position
		rows.append({"physics_tick":Engine.get_physics_frames(),"source_camera_choice":g.camera_choice,"source_state":g.state,"camera_pose":pose(cam),"camera_fov":cam.fov,"camera_height_m":cam.global_position.y,"ring_pose":pose(tire),"ring_velocity":vec(tire.linear_velocity),"ring_angular":vec(tire.angular_velocity),"ring_frozen":tire.freeze,"ring_projected":measure(cam,tire,exclude),"pole_pose":pose(g.pole),"pole_projected":measure(cam,g.pole,exclude),"actual_center_distance_m":Vector2(p.x-pole.x,p.z-pole.z).length(),"actual_ring_flatness":absf(tire.global_basis.y.dot(Vector3.UP)),"actual_ring_hold":g.ring_hold,"actual_elapsed":g.elapsed,"score":g.score,"time_scale":Engine.time_scale,"source_skate_active":g.skate.active,"source_formation_active":g.formation.active})
	if not need(g.state==AdvancedTireTrials.State.RESULT and g.last_result.get("landed",false) and g.last_result.get("distance",99.)<.20 and g.last_result.get("points",0)==100 and g.ring_hold>.28,"Actual normal open bore lands around real pole, one genuine score"):finish(4);return
	finish(0)
