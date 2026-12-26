extends SceneTree
# Actual CareerTireArt output and stock livery on a frozen full-size SUV
# Jolt body. Isolated native material calibration, NOT a gameplay screenshot.
# Same coherent photometric source, lighting, tire orientation and camera
# for each baseline/candidate pair. No post-image grading.
const Art=preload("res://scripts/career_tire_art.gd")
const Grazing=preload("res://scripts/swiss/swiss_last_light_grazing_environment.gd")
var output:=""
var mesh:MeshInstance3D
var body:RigidBody3D
var camera:Camera3D
var exposure:CameraAttributesPhysical
var spec:Dictionary
var normal_mesh:ArrayMesh
var full_mesh:ArrayMesh
var rows:Array=[]
func _initialize()->void:call_deferred("run")
func capture(label:String,full:bool,eye:Vector3,look:Vector3,mm:float,design:=0)->void:
	mesh.mesh=full_mesh if full else normal_mesh
	mesh.material_override=Art.material(spec,design,full)
	camera.attributes=Grazing.capture_lens(exposure,eye.distance_to(look),mm,8.0)
	camera.position=eye;camera.look_at(look)
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var filename:=label+("-full-scan.png" if full else "-baseline.png")
	var rc:=root.get_texture().get_image().save_png(output.path_join(filename))
	rows.append({"file":filename,"full_scan":full,"design":design,"eye":[eye.x,eye.y,eye.z],"look":[look.x,look.y,look.z],"focal_mm":mm,"body_position":[body.position.x,body.position.y,body.position.z],"body_rotation":[body.rotation.x,body.rotation.y,body.rotation.z],"renderer":RenderingServer.get_current_rendering_method(),"save":rc,"active_shader":mesh.material_override.get_shader_parameter("suv_full_scan_enabled")})
	print("SUV SOURCE CAPTURE ",JSON.stringify(rows.back()))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	spec=Art.lookup("suv")
	if not Art.suv_scan_supported(spec):quit(3);return
	normal_mesh=Art.build(spec,640,false)
	full_mesh=Art.build(spec,640,true)
	var world:=WorldEnvironment.new();world.environment=Environment.new();root.add_child(world)
	var sun:=DirectionalLight3D.new();root.add_child(sun)
	exposure=CameraAttributesPhysical.new()
	if not Grazing.apply(world,sun,exposure,72.):quit(4);return
	# Neutral matte reference receiver; the only surfaces being compared are
	# the two tire skins/visual crown meshes under the exact same HDR and key.
	var floor:=StaticBody3D.new();root.add_child(floor)
	var floor_shape:=CollisionShape3D.new();var f:=BoxShape3D.new();f.size=Vector3(30,.2,30);floor_shape.shape=f;floor_shape.position.y=-.1;floor.add_child(floor_shape)
	var receiver:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=f.size;receiver.mesh=box;receiver.position.y=-.1
	var receiver_mat:=StandardMaterial3D.new();receiver_mat.albedo_color=Color("#545553");receiver_mat.roughness=.92;receiver.material_override=receiver_mat;floor.add_child(receiver)
	body=RigidBody3D.new();body.name="SUVPhysicalReference";body.freeze=true;body.mass=float(spec.mass);root.add_child(body)
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width);c.shape=cylinder;c.rotation.x=PI/2;body.add_child(c)
	var heading:=deg_to_rad(313.3);var d:=Vector3(sin(heading),0.,-cos(heading))
	body.rotation.y=atan2(-d.z,d.x);body.position=Vector3(0,float(spec.radius)+.001,0)
	mesh=MeshInstance3D.new();body.add_child(mesh)
	mesh.mesh=normal_mesh;mesh.material_override=Art.material(spec,0,false)
	camera=Camera3D.new();root.add_child(camera);camera.current=true
	root.msaa_3d=Viewport.MSAA_2X
	camera.attributes=Grazing.capture_lens(exposure,3.44,40.,8.)
	var center:=body.position;var side:=Vector3(-d.z,0,d.x)
	camera.position=center-d*3.15-side*1.4+Vector3.UP*(.29-float(spec.radius));camera.look_at(center)
	RenderingServer.render_loop_enabled=true
	# Stabilize the incremental HDR reflection before either screenshot.
	for i in 12:await process_frame;await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false
	var shape_before:=c.shape;var pose_before:=body.transform
	var eye:=camera.position
	for full in [false,true]:await capture("01-road-relative-40mm",full,eye,center,40.)
	var local_front:=body.global_basis.z
	var close:=center+local_front*1.24+d*.62+Vector3.UP*.15
	for full in [false,true]:await capture("02-near-sidewall-50mm",full,close,center,50.)
	close=center-local_front*1.24+d*.62+Vector3.UP*.15
	for full in [false,true]:await capture("03-reverse-sidewall-50mm",full,close,center,50.)
	var tread_eye:=center+d*1.35+local_front*.65+Vector3.UP*.32
	for full in [false,true]:await capture("04-crown-tread-50mm",full,tread_eye,center,50.)
	await capture("05-expedition-livery",true,center+local_front*1.24+d*.62+Vector3.UP*.15,center,50.,1)
	var ok:=rows.size()==9 and c.shape==shape_before and body.transform==pose_before and is_equal_approx(body.mass,19.05)
	for row in rows:ok=ok and int(row.save)==OK and (row.active_shader==true)==bool(row.full_scan)
	var metadata={"actual_physical_tire":spec.id,"source_dims_m":[float(spec.radius)*2.,float(spec.width),float(spec.bead_radius)*2.],"mass_kg":body.mass,"frozen_body_and_cylinder_identical":ok,"resolution":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"lighting":Grazing.metadata(72.),"capture_kind":"actual native CareerTireArt shader/mesh isolated material calibration; not moving gameplay or GPU benchmark","source_candidate":"f02628ea9ebfb36c3840280b4675a41b188e1fa2","photos":rows}
	var file:=FileAccess.open(output.path_join("coverage.json"),FileAccess.WRITE);file.store_string(JSON.stringify(metadata,"\t"))
	print("SUV SOURCE NATIVE QA ",ok," ",JSON.stringify(metadata))
	quit(0 if ok else 5)
