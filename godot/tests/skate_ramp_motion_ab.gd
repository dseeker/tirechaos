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
	var physical:=exposure.duplicate() as CameraAttributesPhysical;physical.frustum_focal_length=18.0;physical.frustum_near=.08;cam.attributes=physical
	arena.add_child(cam);cam.current=true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	build()
	var viewport:=SubViewport.new();viewport.size=Vector2i(640,360);viewport.own_world_3d=false
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport);viewport.world_3d=root.world_3d
	var reference_cam:=Camera3D.new();reference_cam.attributes=cam.attributes.duplicate() as CameraAttributesPhysical
	viewport.add_child(reference_cam);reference_cam.current=true;reference_cam.fov=SkateCameraRig.VERTICAL_FOV;reference_cam.near=.08
	for i in 5:await physics_frame
	# ONE actual real Jolt body and ONE physical ramp. Both rendered
	# cameras share its World3D at the same frames. The locked comparator
	# is illustrative only, not a purported old gameplay feature.
	body.freeze=false;body.linear_velocity=Vector3(12,0,0);body.angular_velocity=Vector3(0,0,-12/.42)
	var air_rows:Array[Dictionary]=[]
	for i in 90:
		await process_frame
		var p:=body.global_position;var vel:=body.linear_velocity
		rig.step(cam,p,vel,1.0/30.0,null,Callable(),false,.42)
		var heading:=GroundEyeCamera.planar(vel)
		var offset:=(-heading).rotated(Vector3.UP,deg_to_rad(50.0))*rig.mount_distance
		reference_cam.global_position=p+offset+Vector3.UP*(SkateCameraRig.EYE_M-.42)
		reference_cam.look_at(p)
		await RenderingServer.frame_post_draw
		var live:=root.get_texture().get_image();var locked:=viewport.get_texture().get_image()
		if live==null or live.get_size()!=Vector2i(1280,720) or locked==null or locked.get_size()!=Vector2i(640,360):quit(3);return
		var live_path:=output.path_join("skate_%04d.png"%i);var locked_path:=output.path_join("locked_%04d.png"%i)
		if live.save_png(live_path)!=OK or locked.save_png(locked_path)!=OK:quit(4);return
		var floor_y:=rig.terrain_y(cam,null,Callable(),p,p)
		var row:Dictionary={"frame":i,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(vel),"locked":LabTrace.vec(reference_cam.global_position),"skate":LabTrace.vec(cam.global_position),"locked_eye_m":reference_cam.global_position.y-rig.terrain_y(cam,null,Callable(),reference_cam.global_position,p),"skate_eye_m":rig.last.ground_eye_m,"clearance_m":p.y-floor_y-.42,"sphere_safe":rig.last.camera_sphere_clear,"framed":rig.last.framed,"locked_sha":FileAccess.get_sha256(locked_path),"skate_sha":FileAccess.get_sha256(live_path)}
		rows.append(row)
		if p.x>5.8 and row.clearance_m>.35:air_rows.append(row)
	var f:=FileAccess.open(output.path_join("ramp-motion-trace.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"actual_single_solver_diagnostic":true,"camera_mount_m":rig.mount_distance,"fps":30,"rows":rows,"air_rows":air_rows},"  "))
	print("RAMP MOTION actual air samples=",air_rows.size()," 90 real twin-camera frames")
	quit(0)
