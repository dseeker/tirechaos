extends SceneTree
# Actual READY player aim control sweep, with no camera or tire transform
# mutations. Settled camera tests are separate production-registry gates.
var g:Node3D
var rows:Array[Dictionary]=[]
var out:=""
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):out=a.trim_prefix("--out=")
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 20:await process_frame
	var previous:Vector3=g.camera.global_position
	var previous_aim:=0.0
	var max_step:=0.0
	var max_heading_delta:=0.0
	var previous_offset:Vector3=previous-g.tire.global_position
	var discontinuities:=0
	var actual_overlap:=0
	var swept_collision:=0
	var max_input_error:=0.0
	var probe:=SphereShape3D.new();probe.radius=.16
	var headings:Array[float]=[]
	for a in range(0,-71,-1):headings.append(float(a))
	for a in range(-69,71):headings.append(float(a))
	for a in range(69,-1,-1):headings.append(float(a))
	for a in headings:
		g.aim_slider.value=a
		for i in 2:await process_frame
		var eye:Vector3=g.camera.global_position
		var offset:Vector3=eye-g.tire.global_position
		var step:=eye.distance_to(previous)
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=probe;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=15;q.exclude=[g.tire.get_rid()]
		var space:PhysicsDirectSpaceState3D=g.camera.get_world_3d().direct_space_state
		var overlap:=not space.intersect_shape(q,1).is_empty()
		if overlap:actual_overlap+=1
		q.transform=Transform3D(Basis.IDENTITY,previous);q.motion=eye-previous
		var sweep:=space.cast_motion(q);var blocked:=sweep.size()>=2 and sweep[0]<.999
		if blocked:swept_collision+=1
		var actual_aim:float=rad_to_deg(g.aim)
		max_input_error=maxf(max_input_error,absf(actual_aim-a))
		var heading_delta:=rad_to_deg(absf(Vector2(previous_offset.x,previous_offset.z).angle_to(Vector2(offset.x,offset.z))))
		max_step=maxf(max_step,step);max_heading_delta=maxf(max_heading_delta,heading_delta)
		if step>1.0:discontinuities+=1
		rows.append({"aim_deg":a,"previous_aim_deg":previous_aim,"step_m":step,"heading_delta_deg":heading_delta,"eye":LabTrace.vec(eye),"ground":g.camera.ground_eye_last,"tire_framed":g.camera.is_position_in_frustum(g.tire.global_position),"sphere_overlap":overlap,"swept_collision":blocked,"actual_aim_deg":actual_aim,"focal_mm":g.camera.lens.focal_mm})
		previous=eye;previous_offset=offset;previous_aim=a
	var report={"actual_ui_aim_value":true,"physical_no_scale_injection":true,"max_step_m":max_step,"max_heading_delta_deg":max_heading_delta,"steps_over_1m":discontinuities,"actual_sphere_overlaps":actual_overlap,"swept_collisions":swept_collision,"max_input_error_deg":max_input_error,"samples":rows}
	print("READY CONTINUOUS SWEEP ",JSON.stringify({"max_step_m":max_step,"max_heading_delta_deg":max_heading_delta,"steps_over_1m":discontinuities,"actual_sphere_overlaps":actual_overlap,"swept_collisions":swept_collision,"max_input_error_deg":max_input_error,"samples":rows.size()}))
	if not out.is_empty():FileAccess.open(out,FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	quit(0)
