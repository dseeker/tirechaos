extends SceneTree
## Actual next-generation descent, public-equivalent Space/C inputs. No body
## transforms, velocity, score, or unlocked career records written by QA.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	var input:=InputEventKey.new();input.pressed=true;input.keycode=key;g._unhandled_input(input)
func sample(g:Node)->Array:
	return [LabTrace.vec(g.tire.global_position),LabTrace.vec(g.tire.linear_velocity),LabTrace.vec(g.tire.angular_velocity),LabTrace.vec(g.camera.global_position),LabTrace.vec(g.camera.global_basis.x),LabTrace.vec(g.camera.global_basis.y),LabTrace.vec(g.camera.global_basis.z),g.camera.fov,g.camera.lens.focal_mm,g.stage_score,g.impact_count,g.state,Engine.time_scale]
func run()->void:
	var g:Node=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(10);g.career.read_only=true
	var witness:Array=[]
	for i in 30:
		await physics_frame;witness.append(sample(g))
	press(g,KEY_SPACE);await ticks(12);press(g,KEY_C);press(g,KEY_C)
	var initial:Vector3=g.tire.global_position;var finite_count:=0;var framed_count:=0;var rejects:=0
	for i in 240:
		await physics_frame;witness.append(sample(g))
		if g.camera.global_position.is_finite():finite_count+=1
		if g.camera.is_position_in_frustum(g.tire.global_position):framed_count+=1
		if g.camera.formation.snapshot().get("camera_safety_rejected",false):rejects+=1
	var ok:bool=g.state=="RUNNING" and g.tire.global_position.distance_to(initial)>5.0 and g.camera.manual==DescentCamera.Shot.FORMATION and finite_count==240 and framed_count>=228 and rejects==0
	print("NORMAL_WITNESS ",JSON.stringify(witness).sha256_text()," samples=",witness.size()," distance=",g.tire.global_position.distance_to(initial)," framed=",framed_count," finite=",finite_count," reject=",rejects," formation=",g.camera.formation.snapshot())
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--witness="):out=a.trim_prefix("--witness=")
	if not out.is_empty():
		var f:=FileAccess.open(out,FileAccess.WRITE);f.store_string(JSON.stringify(witness));f.close()
	print(("PASS " if ok else "FAIL ")+"actual ordinary next-generation Space/C moving formation")
	g.queue_free();await ticks(3);quit(0 if ok else 1)
