extends SceneTree
## Actual isolated engine/Jolt mechanics probe only; not Tire Chaos route.
class WitnessBody extends RigidBody3D:
	var record:Callable
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		if record.is_valid():record.call(state)

class Harness extends Node3D:
	const STEPS:=720
	var mode:=""
	var output:=""
	var origin_frame:=-1
	var input_rows:Array[Dictionary]=[]
	var body_rows:Array[Dictionary]=[]
	var process_rows:Array[Dictionary]=[]
	var actor:WitnessBody
	var finished:=false

	static func desired_factor(tick:int)->float:
		var elapsed:=maxf(0.0,float(tick-60)/120.0)
		if tick<60 or elapsed>=4.0:return 1.0
		return lerpf(1.0,.30,smoothstep(0.0,.16,elapsed)*(1.0-smoothstep(2.95,4.0,elapsed)))
	static func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
	static func pose(t:Transform3D)->Dictionary:return {"origin":vec(t.origin),"basis":[vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]}

	func build()->void:
		var floor:=StaticBody3D.new()
		var box:=BoxShape3D.new();box.size=Vector3(80,1,80)
		var floor_shape:=CollisionShape3D.new();floor_shape.shape=box
		floor.add_child(floor_shape);floor.position=Vector3(0,-.5,0)
		add_child(floor)
		actor=WitnessBody.new();actor.mass=.36;actor.can_sleep=false;actor.contact_monitor=true;actor.max_contacts_reported=8
		actor.continuous_cd=true
		var m:=PhysicsMaterial.new();m.friction=.68;m.bounce=.24
		actor.physics_material_override=m
		var sphere:=SphereShape3D.new();sphere.radius=.22
		var c:=CollisionShape3D.new();c.shape=sphere;actor.add_child(c)
		actor.position=Vector3(0,4,0);actor.linear_velocity=Vector3(5,0,.25);actor.angular_velocity=Vector3(0,0,-12)
		actor.record=_body_step
		add_child(actor)
		# Initial fixture only; no subsequent body mutation.

	func _body_step(state:PhysicsDirectBodyState3D)->void:
		if origin_frame<0 or finished:return
		var frame:=Engine.get_physics_frames()
		var tick:=frame-origin_frame
		if tick<0 or tick>=STEPS:return
		body_rows.append({"tick":tick,"physics_frame":frame,"process_frame":Engine.get_process_frames(),"actual_step":state.step,"reported_time_scale":Engine.time_scale,"body":pose(state.transform),"velocity":vec(state.linear_velocity),"angular_velocity":vec(state.angular_velocity),"contacts":state.get_contact_count()})

	func _physics_process(delta:float)->void:
		if finished:return
		if origin_frame<0:origin_frame=Engine.get_physics_frames()
		var frame:=Engine.get_physics_frames()
		var tick:=frame-origin_frame
		if tick>=STEPS:
			finished=true;Engine.time_scale=1.0;call_deferred("_finish");return
		var target:=desired_factor(tick)
		var prior:=Engine.time_scale
		# Deliberately test the tempting GDScript per-physics write
		# and contrast deterministic 1x physics, not production behavior.
		if mode=="physics-write":Engine.time_scale=target
		input_rows.append({"tick":tick,"physics_frame":frame,"process_frame":Engine.get_process_frames(),"actual_callback_delta":delta,"reported_scale_before":prior,"desired_factor":target,"reported_scale_after":Engine.time_scale})

	func _process(delta:float)->void:
		if origin_frame<0 or finished:return
		var tick:=Engine.get_physics_frames()-origin_frame
		var target:=desired_factor(tick)
		var before:=Engine.time_scale
		if mode=="display-write":Engine.time_scale=target
		# For presentation-1x factor is a passive intended envelope only.
		process_rows.append({"tick":tick,"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"actual_process_delta":delta,"desired_factor":target,"reported_scale_before":before,"reported_scale_after":Engine.time_scale})

	func _finish()->void:
		var f:=FileAccess.open(output,FileAccess.WRITE)
		if f==null:get_tree().quit(4);return
		f.store_string(JSON.stringify({"actual_fixture_only":true,"mode":mode,"physics_hz":Engine.physics_ticks_per_second,"input_rows":input_rows,"body_rows":body_rows,"process_rows":process_rows,"version":Engine.get_version_info()}))
		f.close();get_tree().quit(0)

func _initialize()->void:
	var mode:=""
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-mode="):mode=arg.trim_prefix("--probe-mode=")
		if arg.begins_with("--probe-output="):output=arg.trim_prefix("--probe-output=")
	if mode not in ["display-write","physics-write","presentation-1x"] or output.is_empty() or Engine.physics_ticks_per_second!=120:
		quit(3);return
	Engine.time_scale=1.0
	var h:=Harness.new();h.mode=mode;h.output=output
	root.add_child.call_deferred(h)
	h.build.call_deferred()
