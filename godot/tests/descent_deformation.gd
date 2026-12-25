extends SceneTree
# Physics fixture, real default Jolt solver contact signals/impulses. No
# deformation is injected into the live body or campaign tests.
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func static_box(pos:Vector3,size:Vector3) -> StaticBody3D:
	var b:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	shape.shape=box
	b.add_child(shape)
	b.position=pos
	root.add_child(b)
	return b
func test_tire(pos:Vector3,angle:float=0.0) -> TireDeformableBody:
	var body:=TireDeformableBody.new()
	body.deformation.configure(TireSpec.SPECS[0],0)
	body.mass=20.0
	body.contact_monitor=true
	body.max_contacts_reported=24
	body.continuous_cd=true
	body.can_sleep=false
	var collider:=CollisionShape3D.new()
	var cyl:=CylinderShape3D.new()
	cyl.radius=0.4
	cyl.height=0.25
	collider.shape=cyl
	collider.rotation.x=PI/2
	body.add_child(collider)
	body.position=pos
	body.rotation.y=angle
	root.add_child(body)
	return body
func patch_pose(r:float,w:float,strain:float,n:=Vector3.DOWN,bias:=0.7) -> Dictionary:
	return {"a":Vector4(n.x,n.y,n.z,strain),"b":Vector4(0,-1,0,0),"point_a":n*r+Vector3.BACK*w*0.5*bias,"point_b":Vector3.DOWN*r}
func run() -> void:
	# Geometric QA for all ten hollow shells, CPU mirror of vertex shader.
	for k in TireSpec.SPECS.size():
		var spec:Dictionary=TireSpec.SPECS[k]
		var d:=TireContactDeformer.new()
		d.configure(spec,k)
		var r:float=spec.radius
		var w:float=spec.width
		var mesh:=TireMesh.build_carcass(r,w,spec.tread)
		var a:=mesh.surface_get_arrays(0)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var pose:=patch_pose(r,w,TireContactDeformer.MAX_SQUASH)
		var deformed:=PackedVector3Array()
		var finite:=true
		var min_bore:=1e6
		var max_shift:=0.0
		var opposing_shift:=0.0
		var min_area:=1e6
		for p in v:
			var q:=d.deform_vertex(p,pose)
			deformed.append(q)
			finite=finite and q.is_finite()
			max_shift=maxf(max_shift,q.distance_to(p))
			if p.y>r*0.5: opposing_shift=maxf(opposing_shift,q.distance_to(p))
			min_bore=minf(min_bore,Vector2(q.x,q.y).length())
		for j in range(0,ids.size(),3):
			var e1:=deformed[ids[j+1]]-deformed[ids[j]]
			var e2:=deformed[ids[j+2]]-deformed[ids[j]]
			min_area=minf(min_area,e1.cross(e2).length())
		# The crown and liner along the central radial column retain their
		# original gap, even at the maximum deformation.
		var tread:=d.deform_vertex(Vector3(0,-r,0),pose)
		var liner:=d.deform_vertex(Vector3(0,-0.946*r,0),pose)
		check(finite and min_bore>=r*0.50 and min_area>1e-10,"finite nondegenerate open shell under maximum squash: "+spec.name)
		check(max_shift>r*0.24 and max_shift<r*0.40 and opposing_shift<r*0.002,"localized strong crown flatten, opposite side unchanged: "+spec.name)
		check(tread.distance_to(liner)>r*0.025,"crown wall does not pinch closed: "+spec.name)
		var plus:=d.deform_vertex(Vector3(0,-0.89*r,w*0.49),pose)
		var minus:=d.deform_vertex(Vector3(0,-0.89*r,-w*0.49),pose)
		check(plus.z-w*0.49>absf(minus.z+w*0.49)+w*0.005,"off-center contact bulges loaded shoulder more: "+spec.name)
	var floor:=static_box(Vector3(0,-0.2,0),Vector3(40,0.4,40))
	var gentle:=test_tire(Vector3(0,0.405,0))
	await ticks(100)
	var gentle_peak:float=gentle.deformation.peak_squash
	var gentle_pose:=gentle.deformation.snapshot()
	print("STATIC gentle peak=",gentle_peak," current=",gentle_pose.a.w,",",gentle_pose.b.w," J=",gentle_pose.impulse)
	check(gentle_peak>0.015 and gentle_peak<0.11 and gentle.deformation.contact_count>0,"actual static support load creates subtle squash")
	var active_patch:TireContactDeformer.Patch=gentle.deformation.patches[0] if gentle.deformation.patches[0].active else gentle.deformation.patches[1]
	check(active_patch.world_normal.dot(Vector3.DOWN)>0.88,"solver normal correctly points to ground")
	var initial_local:=active_patch.local_normal
	gentle.linear_velocity=Vector3(3,0,0)
	gentle.angular_velocity=Vector3(0,0,-7.5)
	await ticks(25)
	var rolling_patch:TireContactDeformer.Patch=gentle.deformation.patches[0] if gentle.deformation.patches[0].active else gentle.deformation.patches[1]
	check(rolling_patch.active and rolling_patch.world_normal.dot(Vector3.DOWN)>0.88 and rolling_patch.local_normal.dot(initial_local)<0.8,"rolling load stays in world contact plane while the local tread rotates")
	gentle.queue_free()
	await ticks(2)
	var hard:=test_tire(Vector3(0,4.0,0))
	hard.linear_velocity=Vector3(1,-12,0)
	var measured_j:=0.0
	var hard_sample:Dictionary={}
	for i in 200:
		await physics_frame
		if hard.deformation.normal_impulse>measured_j:
			measured_j=hard.deformation.normal_impulse
			hard_sample=hard.deformation.snapshot()
		if hard.deformation.peak_squash>0.23: break
	print("HARD peak=",hard.deformation.peak_squash," impulse=",measured_j," snapshot=",hard_sample)
	check(measured_j>40.0 and hard.deformation.peak_squash>gentle_peak*2.7,"real hard landing yields greater measured squash")
	check(hard.deformation.peak_squash<=TireContactDeformer.MAX_SQUASH and hard.linear_velocity.is_finite(),"impact response bounded, rigid solver stable")
	var hp:Dictionary=hard.deformation.snapshot()
	var n:=Vector3(hp.a.x,hp.a.y,hp.a.z) if hp.a.w>hp.b.w else Vector3(hp.b.x,hp.b.y,hp.b.z)
	var hmesh:=TireMesh.build_carcass(0.4,0.25,1.0)
	var vertices:PackedVector3Array=hmesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var raw_support:=-1e6
	var deformed_support:=-1e6
	for v in vertices:
		raw_support=maxf(raw_support,v.dot(n))
		deformed_support=maxf(deformed_support,(hard.deformation.deform_vertex(v,hp)+hp.registration).dot(n))
	print("REGISTER support error=",deformed_support-raw_support," registration=",hp.registration)
	check(absf(deformed_support-raw_support)<0.025 and hp.registration.length()>0.035,"visual support stays aligned to contact plane instead of floating")
	# Separate controlled free-flight recovery probe. Lift body clear and
	# suspend gravity so no second collision interrupts the oscillation.
	hard.position=Vector3(0,9,0)
	hard.linear_velocity=Vector3.ZERO
	hard.angular_velocity=Vector3(0,0,6)
	hard.gravity_scale=0.0
	await ticks(100)
	var recovered:=hard.deformation.snapshot()
	print("RECOVERY strain=",recovered.a.w,",",recovered.b.w," overshoot=",hard.deformation.peak_stretch)
	check(hard.deformation.peak_stretch>0.001,"underdamped recovery overshoots elastically")
	check(absf(recovered.a.w)<0.002 and absf(recovered.b.w)<0.002 and recovered.contacts==0 and recovered.registration.length()<0.001,"airborne shell recovers and recenters without perpetual ground squash")
	hard.queue_free()
	await ticks(2)
	var wall:=static_box(Vector3(2.2,2,0),Vector3(0.4,4,8))
	var side:=test_tire(Vector3(-0.2,1.8,0),0.60)
	side.gravity_scale=0.0
	side.linear_velocity=Vector3(9,0,0)
	side.angular_velocity=Vector3(0,0,-12)
	var wall_patch:=Vector3.ZERO
	var wall_peak:=0.0
	for i in 120:
		await physics_frame
		for patch in side.deformation.patches:
			if patch.active and patch.strain>wall_peak:
				wall_peak=patch.strain
				wall_patch=patch.world_normal
		if wall_peak>0.13: break
	print("WALL strain=",wall_peak," normal=",wall_patch)
	check(wall_peak>0.12 and wall_patch.dot(Vector3.RIGHT)>0.80,"oblique wall collision deforms toward actual wall rather than ground")
	check(side.position.is_finite() and side.linear_velocity.is_finite(),"rigid hybrid stays finite on wall")
	side.queue_free()
	await ticks(3)
	# A wall and the floor are both genuine bodies, so the two independent
	# contact patches can overlap in one corner hit.
	var corner:=test_tire(Vector3(1.08,0.92,0),0.0)
	corner.linear_velocity=Vector3(6,-6,0)
	var both:=false
	for i in 90:
		await physics_frame
		var a:=corner.deformation.patches[0]
		var b:=corner.deformation.patches[1]
		if a.strain>0.04 and b.strain>0.04 and absf(a.world_normal.dot(b.world_normal))<0.7:
			both=true
			break
	check(both,"simultaneous floor and wall impulses retain distinct contact patches")
	corner.queue_free()
	wall.queue_free()
	floor.queue_free()
	await ticks(2)
	# Exercise actual campaign launch and replay samples.
	var game:Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	game.power_slider.value=8.0
	game.launch()
	await ticks(240)
	check(game.tire.deformation.update_count>100 and game.tire.deformation.peak_squash>0.01,"actual descent uses solver-driven body")
	check(game.replay_samples.size()>5 and game.replay_samples[0].has("deformation"),"recording includes contact-local patch pose")
	var rec:Dictionary=game.replay_samples.back().deformation
	game._apply_frame(game.replay_samples.back())
	check(game.rubber.get_shader_parameter("contact_patch_a")==rec.a and game.rubber.get_shader_parameter("contact_patch_b")==rec.b and game.rubber.get_shader_parameter("contact_registration")==rec.registration,"replay applies captured deformation parameters")
	print("DEFORMATION QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
