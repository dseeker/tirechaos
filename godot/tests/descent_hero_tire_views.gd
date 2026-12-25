extends SceneTree
# Native asset inspection: same campaign mesh, shader, CC0 scan material and
# real Jolt floor contact. Captures isolated clean and rolled dirt fixture.
var path: String
var standard_spec:Dictionary=TireSpec.SPECS[0]
var body_art: Dictionary={}
var finishes:Dictionary={}
var floor:StaticBody3D
var one_only:=false
var compact:=false

func _initialize() -> void: call_deferred("run")
func tick(n:int) -> void:
	for i in n: await physics_frame

func make_tire(pos:Vector3) -> TireDeformableBody:
	var body:=TireDeformableBody.new()
	body.deformation.configure(standard_spec,0)
	body.mass=standard_spec.mass
	body.contact_monitor=true
	body.max_contacts_reported=24
	body.continuous_cd=true
	body.can_sleep=false
	var collider:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=standard_spec.radius
	shape.height=standard_spec.width
	collider.shape=shape
	collider.rotation.x=PI/2
	body.add_child(collider)
	var visual:=MeshInstance3D.new()
	visual.mesh=TireMesh.build_hero_carcass(standard_spec.radius,standard_spec.width,standard_spec.tread)
	var shader:=ShaderMaterial.new()
	shader.shader=preload("res://shaders/rubber.gdshader")
	shader.set_shader_parameter("radius",standard_spec.radius)
	shader.set_shader_parameter("width",standard_spec.width)
	shader.set_shader_parameter("tread",standard_spec.tread)
	shader.set_shader_parameter("carcass",true)
	shader.set_shader_parameter("contact_deformation",true)
	var finish:=TireFinish.new()
	finish.configure(shader,standard_spec)
	finishes[body]=finish
	visual.material_override=shader
	visual.extra_cull_margin=0.2
	body.add_child(visual)
	body.position=pos
	root.add_child(body)
	body_art[body]=shader
	return body

func fixture_floor() -> void:
	floor=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(50,0.2,15)
	collider.shape=shape
	floor.add_child(collider)
	var visual:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=shape.size
	var material:=StandardMaterial3D.new()
	material.albedo_texture=load("res://assets/terrain/damp_field_albedo.jpg")
	material.normal_enabled=true
	material.normal_texture=load("res://assets/terrain/damp_field_normal.jpg")
	material.roughness=0.96
	material.uv1_scale=Vector3(35,5,10)
	visual.material_override=material
	visual.mesh=box
	floor.add_child(visual)
	floor.position.y=-0.1
	root.add_child(floor)

func label_at(text:String,region:Vector2,font_size:int,color:Color=Color.WHITE,center:bool=true) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color(0.02,0.04,0.06,0.95))
	label.add_theme_constant_override("outline_size",5)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	label.position=Vector2(region.x-250 if center else region.x,region.y)
	label.size=Vector2(500,80)
	return label

func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): path=a.trim_prefix("--capture-dir=")
		if a=="--one-only": one_only=true
		if a=="--compact": compact=true
	if path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	if compact: root.msaa_3d=Viewport.MSAA_DISABLED
	fixture_floor()
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#75899b")
	e.background_intensity=14500.0
	e.background_energy_multiplier=1.0
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("#d7e5ef")
	e.ambient_light_energy=0.85
	e.tonemap_mode=Environment.TONE_MAPPER_AGX
	e.tonemap_exposure=1.1
	e.ssao_enabled=not compact
	env.environment=e
	# Match the project's photometric light-unit setting. Without a physical
	# camera exposure, Forward+ clips a real daylight sun to white.
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=250.0
	exposure.exposure_sensitivity=125.0
	env.camera_attributes=exposure
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43,-40,0)
	sun.light_intensity_lux=72000.0
	sun.light_energy=1.0
	sun.light_temperature=5550.0
	sun.shadow_enabled=true
	root.add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-25,150,0)
	fill.light_intensity_lux=18000.0
	fill.light_energy=1.0
	fill.light_temperature=6800.0
	root.add_child(fill)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(1.20,0.75,1.35)
	cam.look_at(Vector3(0,0.39,0))
	cam.fov=34
	cam.current=true
	var body:=make_tire(Vector3(0,0.405,0))
	await tick(120)
	body.deformation.apply(body_art[body])
	body.freeze=true
	# Frame clean scan material, actual settled contact pose.
	var canvas:=CanvasLayer.new()
	root.add_child(canvas)
	var viewport_size:=root.get_visible_rect().size
	var title:=label_at("TIRE CHAOS  /  HERO TIRE",Vector2(viewport_size.x*0.5,26),28,Color("#ffb565"))
	title.position.x=0
	title.size.x=viewport_size.x
	canvas.add_child(title)
	var foot:=label_at("PHOTOGRAPHED TREAD + SIDEWALL  •  HOLLOW  •  REAL JOLT SUPPORT",Vector2(viewport_size.x*0.5,viewport_size.y-56),17,Color.WHITE)
	foot.position.x=0
	foot.size.x=viewport_size.x
	canvas.add_child(foot)
	await capture("01-scanned-hero-tire")
	if one_only: quit();return
	# Let the same exact body roll naturally across the dirt contact fixture.
	body.freeze=false
	body.linear_velocity=Vector3(6,0,0)
	body.angular_velocity=Vector3(0,0,-15)
	for i in 420:
		await physics_frame
		finishes[body].step_contact(body,body.get_colliding_bodies().has(floor),"DIRT",Vector3.UP,1.0/120.0)
	body.deformation.apply(body_art[body])
	finishes[body].upload()
	body.freeze=true
	var pose:=body.deformation.snapshot()
	var p:=body.position
	cam.position=p+Vector3(1.20,0.36,1.35)
	cam.look_at(p)
	foot.text="REAL ROLL THROUGH DIRT   •   TRANSFER %.0f%% PEAK   •   %d CONTACT SAMPLES"%[finishes[body].peak_soil*100.0,finishes[body].contacts_applied]
	await capture("02-real-dirt-transfer")
	print("SOIL ",finishes[body].peak_soil," contacts ",finishes[body].contacts_applied," deformation ",pose.a.w)
	quit()

func capture(name:String) -> void:
	RenderingServer.render_loop_enabled=true
	for i in (2 if compact else 4):
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("CAPTURE ",name," ",image.save_png(path.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
