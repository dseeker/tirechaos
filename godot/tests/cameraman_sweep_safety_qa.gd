extends SceneTree
## Isolated actual Jolt collision fixtures for the optional Cameraman adapter.
## These are synthetic adversarial geometry and a real solver-driven rigid
## body, not a public game run, career result, or rendered visual QA.
## godot --headless --path godot --script res://tests/cameraman_sweep_safety_qa.gd -- --camera-cameraman-formation
## Add --no-camera-cameraman-formation for the explicit-negative legacy path.

var world: Node3D
var camera: Camera3D
var backend:=CameramanFormationBackend.new()
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func obstacle(pos:Vector3,size:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new();body.position=pos;body.collision_layer=1
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box
	body.add_child(shape);world.add_child(body);return body
func clear_at(p:Vector3)->bool:
	var sphere:=SphereShape3D.new();sphere.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,p);q.collision_mask=1
	return camera.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func run()->void:
	world=Node3D.new();root.add_child(world)
	camera=Camera3D.new();world.add_child(camera);camera.make_current();camera.position=Vector3(0,4,0)
	var low_wall:=obstacle(Vector3(0,4,0),Vector3(1,8,16))
	await ticks(4)
	backend.offset(camera,Vector3(-6,4,0),Vector3.ZERO,0.,0.,3.0,8.0,1.0/120.0)
	var start:=Vector3(-6,4,0);var target:=Vector3(6,4,0)
	var crossed:=backend.safe_travel(camera,start,target,Callable(),.45)
	check(clear_at(start) and clear_at(target),"high-speed wall cast endpoints clear")
	check(clear_at(crossed) and crossed.x<-.5,"uncut high-speed sweep does not cross solid wall")
	print("HIGH_SPEED actual 12m cast result=",crossed," state=",backend.snapshot())
	low_wall.queue_free();await ticks(4)
	var enclosing:=obstacle(Vector3(0,5,0),Vector3(10,10,10))
	await ticks(4)
	start=Vector3(0,5,0);target=Vector3(.5,5,0)
	check(not clear_at(start) and not clear_at(target),"adversarial inside-collider fixture really overlaps")
	var blocked:=backend.safe_travel(camera,start,target,Callable(),.45)
	print("INSIDE actual result=",blocked," independent_clear=",clear_at(blocked)," state=",backend.snapshot())
	check(clear_at(blocked),"inside-collider fallback must return a sphere-clear output")
	check(backend.snapshot().get("recovery_count",0)==1 and backend.snapshot().get("unresolved_count",0)==0,"recovery telemetry identifies exactly one real recovery")
	# A stationary overlapping start follows the same recovery gate.
	var stationary:=backend.safe_travel(camera,start,start,Callable(),.45)
	check(stationary.is_finite() and clear_at(stationary),"zero-distance overlapping start recovers independently")
	enclosing.queue_free();await ticks(4)
	var impossible:=obstacle(Vector3(0,5,0),Vector3(100,100,100))
	await ticks(4)
	var none:=backend.safe_travel(camera,start,target,Callable(),.45)
	check(not none.is_finite() and backend.snapshot().get("unresolved_count",0)==1 and not backend.snapshot().sphere_clear,"no bounded escape emits explicit rejection, never a blocked replacement pose")
	camera.global_position=start
	var trapped_drone:=FormationDrone.new()
	var plugin_requested:=CameramanFormationBackend.requested(camera)
	trapped_drone.step(camera,Vector3(0,5,-2),Vector3.ZERO,.5,1.0/120.0)
	if plugin_requested:
		check(trapped_drone.snapshot().get("camera_safety_rejected",false) and camera.global_position==start and camera.global_position.is_finite(),"formation caller holds its prior finite output when no bounded escape exists")
	else:
		check(trapped_drone.snapshot().backend=="legacy" and trapped_drone.snapshot().cameraman=={},"explicit negative keeps legacy camera backend")
	impossible.queue_free();await ticks(4)
	obstacle(Vector3(0,-.5,0),Vector3(1000,1,1000))
	obstacle(Vector3(0,3,-4),Vector3(4,8,2))
	var body:=RigidBody3D.new();body.position=Vector3(-20,.8,0);body.collision_layer=2;body.collision_mask=1;body.mass=25.0
	var cs:=CollisionShape3D.new();var tire:=SphereShape3D.new();tire.radius=.5;cs.shape=tire;body.add_child(cs);world.add_child(body)
	camera.global_position=Vector3(-24,2.4,1.5);camera.look_at(body.global_position)
	await ticks(2)
	body.linear_velocity=Vector3(35,0,0)
	body.angular_velocity=Vector3(0,0,-70)
	var drone:=FormationDrone.new();var initial:=body.global_position;var finite_count:=0;var framed_count:=0;var clear_count:=0;var max_speed:=0.0;var rejects:=0;var witness:Array=[]
	for i in 180:
		await physics_frame
		drone.step(camera,body.global_position,body.linear_velocity,.5,1.0/120.0,func(_x:float,_z:float):return 0.0)
		if camera.global_position.is_finite():finite_count+=1
		if camera.is_position_in_frustum(body.global_position):framed_count+=1
		if clear_at(camera.global_position):clear_count+=1
		if drone.snapshot().get("camera_safety_rejected",false):rejects+=1
		max_speed=maxf(max_speed,body.linear_velocity.length())
		witness.append([LabTrace.vec(body.global_position),LabTrace.vec(body.linear_velocity),LabTrace.vec(body.angular_velocity),LabTrace.vec(camera.global_position),LabTrace.vec(camera.global_basis.x),LabTrace.vec(camera.global_basis.y),LabTrace.vec(camera.global_basis.z)])
	var distance:=initial.distance_to(body.global_position)
	print("HIGH_SPEED_WITNESS ",JSON.stringify(witness).sha256_text()," plugin_requested=",plugin_requested)
	print("HIGH_SPEED actual Jolt rigid fixture speed=",max_speed," m/s distance=",distance," m clear=",clear_count," finite=",finite_count," framed=",framed_count," rejects=",rejects," formation=",drone.snapshot())
	check(max_speed>27.7778 and distance>20.0,"actual rigid fixture passes 100km/h and physically advances")
	check(finite_count==180 and clear_count==180 and framed_count>=171 and rejects==0,"ordinary high-speed formation remains finite sphere-clear and at least 95% framed")
	check(drone.snapshot().backend==("cameraman" if plugin_requested else "legacy"),"requested optional backend or explicit-negative legacy is actually selected")
	print("SWEEP QA ",checks," assertions ",failures," failures")
	quit(0 if failures==0 else 1)
