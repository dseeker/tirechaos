extends SceneTree
# Small native optics fixture: real game terrain, lighting, cow rig, tire and
# PBR props, but only selected objects to avoid software GPU memory pressure.
# No gameplay, collisions, score, or injected screenshots.
var world:MountainWorld
var camera:DescentCamera
var output:String
var detail_only:=false
func _initialize() -> void: call_deferred("run")
func instance(mesh:Mesh,x:float,z:float,offset_y:float=0.0,scale_factor:float=1.0) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.position=Vector3(x,world.height(x,z)+offset_y,z)
	node.scale=Vector3.ONE*scale_factor
	world.add_child(node)
	return node
func snap(label:String) -> void:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," result ",im.save_png(output.path_join(label+".png"))," LENS ",JSON.stringify(camera.lens_snapshot()))
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): output=a.trim_prefix("--capture-dir=")
		if a=="--detail-only": detail_only=true
	if output.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_HEXAGON)
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_MEDIUM,false)
	world=MountainWorld.new()
	root.add_child(world)
	world.biome=0
	world.theme=0
	world.finish_x=110.0
	world._lighting(false)
	world._terrain()
	world.add_child(world.targets)
	var cow:=DescentTarget.new()
	cow.kind=3
	cow.target_id="OPTICAL_FIXTURE_COW"
	cow.position=Vector3(26.0,world.height(26,0)+.53,0)
	# Body parallel to Z so camera from -X sees its side profile.
	world.targets.add_child(cow)
	cow._set_animal_clip("graze",1.3)
	var boulder:Mesh=world._import_mesh("boulder")
	var barrel:Mesh=world._import_mesh("barrel")
	var crate:Mesh=world._import_mesh("crate")
	for p in [Vector2(32,-2.0),Vector2(35,1.3),Vector2(42,-3),Vector2(52,1.0)]:
		if boulder!=null:instance(boulder,p.x,p.y,-.2,1.8)
	for p in [Vector2(30,2.1),Vector2(34,-1.7),Vector2(44,0.5)]:
		if barrel!=null:instance(barrel,p.x,p.y,.0,1.8)
	for p in [Vector2(30,-3.0),Vector2(37,3.8),Vector2(49,-1.0)]:
		if crate!=null:instance(crate,p.x,p.y,.0,1.7)
	# Sparse background pine models provide fine edges for visible bokeh.
	var pine:Mesh=world._import_mesh("pine")
	for p in [Vector2(36,3.8),Vector2(39,-4.0),Vector2(46,2.8),Vector2(58,-5.7)]:
		if pine!=null:instance(pine,p.x,p.y,.0,4.0)
	var tire:=MeshInstance3D.new()
	tire.mesh=TireMesh.build_carcass(.4,.25,1.0)
	var rubber:=ShaderMaterial.new()
	rubber.shader=preload("res://shaders/rubber.gdshader")
	rubber.set_shader_parameter("radius",.4)
	rubber.set_shader_parameter("width",.25)
	rubber.set_shader_parameter("tread",1.0)
	rubber.set_shader_parameter("carcass",true)
	tire.material_override=rubber
	tire.position=Vector3(25.3,world.height(25.3,-1.2)+.4,-1.2)
	tire.rotation.y=.35
	world.add_child(tire)
	camera=DescentCamera.new()
	camera.near=.08
	camera.far=650.0
	root.add_child(camera)
	camera.current=true
	if detail_only:
		# Closer telephoto carcass detail, same pose and subject distance for
		# both aperture comparisons. Cow and props remain physically farther
		# from the lens; this is a controlled optical inspection, not gameplay.
		var tread_subject:=tire.global_position+Vector3(-.18,.025,-.075)
		camera.position=tread_subject+Vector3(-2.20,.30,-1.35)
		camera.position.y=maxf(camera.position.y,world.height(camera.position.x,camera.position.z)+.68)
		camera.look_at(tread_subject)
		camera.apply_cinematic_lens(.12,world,72.0,16.0,tread_subject,false,"FIXTURE_CLOSE_STOPPED",true)
		await snap("04-fixture-close-72mm-f16-stopped")
		camera.apply_cinematic_lens(.12,world,72.0,2.4,tread_subject,false,"FIXTURE_CLOSE_DETAIL",true)
		await snap("05-fixture-close-72mm-f24-bokeh")
		quit(0)
		return
	var subject:=cow.global_position+Vector3.UP*.15
	camera.position=subject+Vector3(-5.65,.55,-.85)
	camera.look_at(subject)
	# 24mm hyperfocal: foreground tire/animal and far hill are both readable.
	camera.apply_cinematic_lens(.12,world,24.0,9.0,subject,true,"FIXTURE_WIDE",true)
	await snap("01-fixture-24mm-f9-wide")
	# Same telephoto pose/FOV, stopped aperture vs shallow focus: optical
	# difference is from real render DOF, not repositioning or image editing.
	camera.apply_cinematic_lens(.12,world,72.0,16.0,subject,false,"FIXTURE_STOPPED",true)
	await snap("02-fixture-72mm-f16-stopped")
	camera.apply_cinematic_lens(.12,world,72.0,2.4,subject,false,"FIXTURE_DETAIL",true)
	await snap("03-fixture-72mm-f24-bokeh")
	quit(0)
