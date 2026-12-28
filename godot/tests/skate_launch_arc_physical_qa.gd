extends SceneTree
## Actual lightweight Jolt cylinder and source Highland collision patch.
## This is an isolated camera/rolling diagnostic, not full stage score QA.
const Fit=preload("res://scripts/impact_framing.gd")
var ground:=RegionalTerrainScale.new()
var camera:Camera3D
var tire:RigidBody3D
var checks:=0;var bad:=0;var tire_index:=14
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func height(x:float,z:float)->float:return ground.collision_height(x,z)
func _initialize()->void:call_deferred("run")
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--skate-tire-index="):tire_index=clampi(arg.trim_prefix("--skate-tire-index=").to_int(),0,14)
	ground.configure(1)
	var stage:=Node3D.new();root.add_child(stage);var vertices:=PackedVector3Array()
	for x in range(-40,50,2):
		for z in range(-24,25,2):
			var a:=Vector3(x,height(x,z),z);var b:=Vector3(x+2,height(x+2,z),z);var c:=Vector3(x,height(x,z+2),z+2);var d:=Vector3(x+2,height(x+2,z+2),z+2)
			vertices.append_array([a,b,c,b,d,c])
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1
	var receiver_arrays:Array=[];receiver_arrays.resize(Mesh.ARRAY_MAX);receiver_arrays[Mesh.ARRAY_VERTEX]=vertices
	var receiver_mesh:=ArrayMesh.new();receiver_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,receiver_arrays)
	var collider:=CollisionShape3D.new();collider.shape=receiver_mesh.create_trimesh_shape();floor_body.add_child(collider);stage.add_child(floor_body)
	var spec:Dictionary=CareerTireArt.lookup(CareerProgress.TIRE_IDS[tire_index]);var radius:float=spec.radius;var width:float=spec.width
	tire=RigidBody3D.new();tire.name="ActualUltraTire";tire.mass=float(spec.mass);tire.inertia=Vector3(6395.97,6395.97,11041.17) if tire_index==14 else Vector3.ZERO;tire.collision_layer=4;tire.collision_mask=1;tire.linear_damp=.035;tire.angular_damp=.035;tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=8;tire.can_sleep=false
	var material:=PhysicsMaterial.new();material.friction=.84;material.bounce=.16;tire.physics_material_override=material
	var body_shape:=CylinderShape3D.new();body_shape.radius=radius;body_shape.height=width;var body_collider:=CollisionShape3D.new();body_collider.shape=body_shape;body_collider.rotation.x=PI*.5;tire.add_child(body_collider)
	tire.position=Vector3(-12.0,467.1616 if tire_index==14 else height(-12.0,0.0)+radius+.15,0.0);stage.add_child(tire)
	camera=Camera3D.new();camera.keep_aspect=Camera3D.KEEP_HEIGHT;camera.fov=CinematicLens.fov_for_mm(24.0);camera.near=.08;stage.add_child(camera);camera.make_current();camera.position=Vector3(-12.0,466.6962,-7.5);camera.look_at(tire.position)
	var rig:=SkateCameraRig.new();rig.resume(camera,true)
	await physics_frame;tire.freeze=false;tire.linear_velocity=Vector3(3.934711,-.719751,-.002499);tire.angular_velocity=Vector3(0.,0.,-3.934711/radius)
	var start:=tire.position;var body:Array=[];var camera_rows:Array=[];var full:=0;var minimum_horizontal:=INF;var maximum_eye:=0.0;var min_eye:=INF;var max_step:=0.0;var cuts:=0;var clear:=0;var arc_finished:=false;var contact_frames:=0;var min_gap:=INF;var max_gap:=-INF
	for i in 420:
		await physics_frame
		var gap:float=tire.global_position.y-height(tire.global_position.x,tire.global_position.z)-radius
		min_gap=minf(min_gap,gap);max_gap=maxf(max_gap,gap);contact_frames+=int(tire.get_contact_count()>0)
		body.append([LabTrace.vec(tire.global_position),LabTrace.vec(tire.linear_velocity),LabTrace.vec(tire.angular_velocity),LabTrace.vec(tire.global_basis.x),LabTrace.vec(tire.global_basis.y),LabTrace.vec(tire.global_basis.z)])
		if i%4!=0:continue
		rig.step(camera,tire.global_position,tire.linear_velocity,1.0/30.0,null,height,false,radius);camera.fov=CinematicLens.fov_for_mm(18.0)
		var fit:=Fit.projected(camera,tire.global_position,tire.global_basis,radius,width);var snapshot:=rig.snapshot()
		full+=int(fit.full);clear+=int(snapshot.camera_sphere_clear);minimum_horizontal=minf(minimum_horizontal,float(snapshot.horizontal_m));maximum_eye=maxf(maximum_eye,float(snapshot.ground_eye_m));min_eye=minf(min_eye,float(snapshot.ground_eye_m));max_step=maxf(max_step,float(snapshot.camera_step_m));cuts=int(snapshot.emergency_cuts)
		if rig.launch_arc_elapsed>0.0 and not rig.launch_arc_active:arc_finished=true
		camera_rows.append([i,fit.full,snapshot.horizontal_m,snapshot.ground_eye_m,snapshot.camera_sphere_clear,snapshot.get("launch_arc_active",false),str(fit.bounds),LabTrace.vec(camera.position)])
	var enabled:=SkateCameraRig.launch_arc_requested(OS.get_cmdline_user_args()) and radius>=SkateCameraRig.LAUNCH_ARC_MIN_RADIUS
	check(tire.global_position.distance_to(start)>5.0 and body.size()==420 and contact_frames>300 and min_gap>-.30 and max_gap<1.0,"actual Jolt cylinder naturally rolls/contact through source Highland patch")
	check(clear==camera_rows.size() and cuts==0,"actual camera sphere remains clear and no emergency cuts")
	if enabled:
		check(full==camera_rows.size() and arc_finished and minimum_horizontal>=4.0 and min_eye>=.30,"complete giant envelope throughout initial arc and ordinary mount exit, fixed low eye")
	elif tire_index==14:check(full<camera_rows.size() and minimum_horizontal<3.0,"legacy straight handoff reproduces initial real giant crop")
	else:check(rig.launch_arc_elapsed==0.0 if radius<SkateCameraRig.LAUNCH_ARC_MIN_RADIUS else true,"small/ordinary tire path does not engage optional giant handoff")
	print("SKATE PHYSICAL ARC ",JSON.stringify({"tire_id":CareerProgress.TIRE_IDS[tire_index],"actual_jolt_body_witness":JSON.stringify(body).sha256_text(),"camera_witness":JSON.stringify(camera_rows).sha256_text(),"actual_motion_m":tire.global_position.distance_to(start),"actual_final_body":LabTrace.vec(tire.global_position),"contact_frames":contact_frames,"min_ground_gap":min_gap,"max_ground_gap":max_gap,"frames":camera_rows.size(),"full":full,"min_horizontal_m":minimum_horizontal,"max_eye_m":maximum_eye,"min_eye_m":min_eye,"camera_max_step_m":max_step,"camera_clear":clear,"cuts":cuts,"arc_finished":arc_finished,"rows":camera_rows}))
	print("SKATE PHYSICAL QA ",checks-bad,"/",checks);quit(bad)
