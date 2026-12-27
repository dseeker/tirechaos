extends SceneTree
# Diagnostic actual Jolt body over a physical ramp, never staged airborne.
# One ordinary release setup; thereafter solver drives the motion.
var arena:Node3D
var cam:Camera3D
var body:RigidBody3D
var rig:=SkateCameraRig.new()
var output:=""
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var snapshots:=0
var capture_pending:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func box(p:Vector3,s:Vector3,angle:float,c:Color)->void:
	var n:=StaticBody3D.new();n.collision_layer=1;n.collision_mask=0;arena.add_child(n);n.position=p;n.rotation.z=angle
	var sh:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=s;sh.shape=shape;n.add_child(sh)
	var m:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s;m.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=c;mat.roughness=.85;m.material_override=mat;n.add_child(m)
func build()->void:
	arena=Node3D.new();root.add_child(arena)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#778ba2");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#b1c7d7");env.environment.ambient_light_energy=.32;env.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	var exposure:=CameraAttributesPhysical.new();exposure.exposure_aperture=8.0;exposure.exposure_shutter_speed=400;exposure.exposure_sensitivity=100;env.camera_attributes=exposure;arena.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,-35,0);sun.light_intensity_lux=70000.0;sun.light_energy=1.0;sun.shadow_enabled=true;arena.add_child(sun)
	box(Vector3(15,-.31,0),Vector3(70,.62,20),0.0,Color("#687d4d"))
	box(Vector3(3.2,.72,0),Vector3(5.1,.28,4),.27,Color("#8c7762"))
	# Actual obstacle beside the path exercises swept camera safety.
	box(Vector3(8.5,.9,3.8),Vector3(.4,1.8,.65),0.0,Color("#816751"))
	body=RigidBody3D.new();body.mass=19.05;body.collision_layer=2;body.collision_mask=1;body.continuous_cd=true;body.can_sleep=false;arena.add_child(body)
	var shape:=CylinderShape3D.new();shape.radius=.42;shape.height=.25
	var sh:=CollisionShape3D.new();sh.shape=shape;sh.rotation.x=PI/2;body.add_child(sh)
	var mesh:=MeshInstance3D.new();mesh.mesh=TireMesh.build_carcass(.42,.25,1.0)
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/rubber.gdshader");mat.set_shader_parameter("radius",.42);mat.set_shader_parameter("width",.25);mat.set_shader_parameter("tread",1.0);mat.set_shader_parameter("carcass",true);mesh.material_override=mat;body.add_child(mesh)
	var phys:=PhysicsMaterial.new();phys.friction=.7;phys.bounce=.14;body.physics_material_override=phys
	body.position=Vector3(-1,.43,0);body.freeze=true
	cam=Camera3D.new();cam.fov=SkateCameraRig.VERTICAL_FOV;cam.near=.08
	var physical:=exposure.duplicate() as CameraAttributesPhysical;physical.frustum_focal_length=SkateCameraRig.FOCAL_MM;physical.frustum_near=.08;cam.attributes=physical
	arena.add_child(cam);cam.current=true
func capture_snapshot()->void:
	var im:=root.get_texture().get_image()
	check(im!=null and not im.is_empty() and im.save_png(output.path_join("real-airborne-%02d.png"%snapshots))==OK,"actual continuous native airborne frame")
	snapshots+=1;capture_pending=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=true
	build()
	for i in 5:await physics_frame
	# Staged only initial ground release; no subsequent body mutation.
	body.freeze=false;body.linear_velocity=Vector3(12,0,0);body.angular_velocity=Vector3(0,0,-12/.42)
	var air_rows:Array[Dictionary]=[]
	var max_eye:=0.0;var min_eye:=INF;var framed:=0;var max_step:=0.0
	for i in 420:
		await physics_frame
		var p:=body.global_position;var vel:=body.linear_velocity
		rig.step(cam,p,vel,1.0/120.0,null,Callable(),false,.42)
		var floor_y:=rig.terrain_y(cam,null,Callable(),p,p)
		var row:=rig.snapshot();row["tick"]=i;row["tire"]=LabTrace.vec(p);row["velocity"]=LabTrace.vec(vel);row["air_clearance"]=p.y-floor_y-.42;row["ground"]=floor_y
		rows.append(row)
		min_eye=minf(min_eye,float(row.ground_eye_m));max_eye=maxf(max_eye,float(row.ground_eye_m))
		if bool(row.framed):framed+=1
		max_step=maxf(max_step,absf(float(row.camera_vertical_delta_m)))
		if p.x>5.8 and row.air_clearance>.35:air_rows.append(row)
		# Draw continuously in native; schedule a capture without awaiting a GPU
		# frame mid-sample. Physics and camera both advance every actual tick.
		if not output.is_empty() and p.x>5.8 and row.air_clearance>.35 and snapshots<3 and not capture_pending and (snapshots==0 or i%12==0):
			capture_pending=true
			RenderingServer.frame_post_draw.connect(capture_snapshot,CONNECT_ONE_SHOT)
	if capture_pending:await RenderingServer.frame_post_draw
	if not output.is_empty():check(snapshots==3,"three continuous actual native airborne images")
	check(air_rows.size()>12,"real solver launched body over ramp")
	var tire_low:=INF;var tire_high:=-INF;var eye_low:=INF;var eye_high:=-INF;var air_framed:=0
	for r in air_rows:
		tire_low=minf(tire_low,float(r.tire[1]));tire_high=maxf(tire_high,float(r.tire[1]))
		eye_low=minf(eye_low,float(r.position[1]));eye_high=maxf(eye_high,float(r.position[1]))
		air_framed+=int(bool(r.framed))
	var tire_travel:=tire_high-tire_low;var camera_travel:=eye_high-eye_low
	check(air_rows.size()>0 and tire_travel>.35 and camera_travel<tire_travel*.72,"independent ground operator does not copy airborne vertical bob")
	check(min_eye>=SkateCameraRig.CLEARANCE_M-.03,"actual ground clearance protected")
	check(framed>rows.size()*.94 and air_framed>air_rows.size()*.90,"actual moving subject tracked through true airborne")
	var sphere_clear:=0
	for r in rows:sphere_clear+=int(bool(r.camera_sphere_clear))
	check(sphere_clear==rows.size(),"swept camera sphere never overlaps physical terrain or moving body")
	check(rig.emergency_cuts<=3,"no routine emergency camera teleports")
	check(cam.global_position.is_finite() and cam.global_basis.is_finite(),"camera finite through real movement")
	var summary:Dictionary={"actual_solver_diagnostic":true,"air_samples":air_rows.size(),"tire_air_vertical_travel_m":tire_travel,"camera_air_vertical_travel_m":camera_travel,"framed":framed,"air_framed":air_framed,"min_ground_eye_m":min_eye,"max_ground_eye_m":max_eye,"max_vertical_step_m":max_step,"safety_count":rig.safety_count,"rows":rows}
	print("SKATE DAMPED CAMERA ",JSON.stringify(summary if rows.size()<10 else {"air_samples":air_rows.size(),"tire_travel":tire_travel,"camera_travel":camera_travel,"framed":framed,"min_eye":min_eye,"max_eye":max_eye,"safety":rig.safety_count}))
	if not output.is_empty():
		var f:=FileAccess.open(output.path_join("skate-physical-ramp-trace.json"),FileAccess.WRITE);f.store_string(JSON.stringify(summary,"  "))
	print("SKATE QA ",checks," checks, ",failures," failures")
	quit(int(failures>0))
