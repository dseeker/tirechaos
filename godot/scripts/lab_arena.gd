class_name LabArena
extends Node3D

const RAMP_ANGLE := -0.22
const RAMP_CENTER := Vector3(-7.0, 1.28, 0.0)
const RAMP_SIZE := Vector3(12.0, 0.4, 5.2)
const SPAWN_X := -11.8
var targets: Array[LabTarget] = []
var environment: Environment
var key_light: DirectionalLight3D
var fill_lights: Array[OmniLight3D] = []
var probe: ReflectionProbe

func build() -> void:
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://shaders/wet_concrete.gdshader")
	var steel := material(Color("#374652"), 0.83, 0.48)
	var rust := material(Color("#986147"), 0.52, 0.65)
	var wood := material(Color("#9b7046"), 0.02, 0.84)
	var yellow := material(Color("#eaa73d"), 0.2, 0.48)
	var dark := material(Color("#17212a"), 0.65, 0.56)
	box(Vector3(38,0.5,23), Vector3(1,-0.25,0), concrete)
	var ramp := box(RAMP_SIZE,RAMP_CENTER,steel)
	ramp.rotation.z = RAMP_ANGLE
	# Mark the launch lane with edge stripes and transverse steel tread plates.
	for side in [-1,1]:
		var rail := decoration(Vector3(12,0.035,0.085), Vector3.ZERO, yellow)
		ramp.add_child(rail)
		rail.position = Vector3(0,0.219,side*2.35)
	for i in 12:
		var strip := decoration(Vector3(0.055,0.02,5.0), Vector3.ZERO,dark)
		ramp.add_child(strip)
		strip.position = Vector3(-5.4+i,0.207,0)
	# Support legs and surrounding industrial geometry.
	for x in [-12.0,-8.0,-4.0]:
		for z in [-2.4,2.4]:
			var h := surface_y(x)-0.25
			box(Vector3(0.24,h,0.24),Vector3(x,h/2,z),dark)
	for z in [-10.8,10.8]:
		box(Vector3(38,1.0,0.45),Vector3(1,0.5,z),steel)
		for i in 12:
			var x := -16.0 + i*3.1
			box(Vector3(0.20,3.8,0.25),Vector3(x,1.9,z),dark)
			place_decoration(Vector3(0.45,0.13,0.45),Vector3(x,3.8,z),yellow)
	for i in 5:
		var x := 1.5+i*4.3
		# Low-poly corrugated containers and their frames form the yard backdrop.
		box(Vector3(3.9,2.55,2.5),Vector3(x,1.275,-7.5),rust if i%2==0 else steel)
		for rib in 12:
			place_decoration(Vector3(0.08,2.4,0.09),Vector3(x-1.82+rib*0.33,1.28,-6.20),dark)
		place_decoration(Vector3(3.95,0.11,2.6),Vector3(x,2.52,-7.5),dark)
	# Yellow industrial gantry and floodlights.
	for x in [-3.0,11.0]:
		for z in [-5.0,5.0]:
			box(Vector3(0.20,6.0,0.20),Vector3(x,3.0,z),yellow)
		box(Vector3(0.28,0.28,10.2),Vector3(x,6.0,0),yellow)
	for z in [-5.0,5.0]:
		box(Vector3(14.2,0.28,0.28),Vector3(4,6,z),dark)
	for x in [-3.0,11.0]:
		for z in [-5.0,5.0]:
			var lamp := OmniLight3D.new()
			lamp.light_intensity_lumens = 18000.0
			lamp.light_temperature = 4800.0 if z>0 else 2900.0
			lamp.omni_range = 15.0
			WebProfile.apply_lamp(lamp)
			lamp.light_size = 0.2
			lamp.shadow_enabled = z>0
			add_child(lamp)
			lamp.position = Vector3(x,5.65,z)
			fill_lights.append(lamp)
			var bulb := material(Color("#f6c37c"),0.1,0.3)
			bulb.emission_enabled = true
			bulb.emission = Color("#ffc58a")
			bulb.emission_energy_multiplier = 2.5
			place_decoration(Vector3(0.65,0.13,0.38),Vector3(x,5.82,z),bulb)
	_setup_light()
	# Lane markings on the floor, no collision.
	for i in 16:
		place_decoration(Vector3(0.55,0.008,0.075),Vector3(-0.2+i,0.008,2.3),yellow)
		place_decoration(Vector3(0.55,0.008,0.075),Vector3(-0.2+i,0.008,-2.3),yellow)

func surface_y(x: float) -> float:
	var top := RAMP_CENTER.y + RAMP_SIZE.y/2.0/cos(RAMP_ANGLE)
	return maxf(0.0,top + tan(RAMP_ANGLE)*(x-RAMP_CENTER.x)) if x < -1.05 and x > -13.1 else 0.0

func surface_normal(x: float) -> Vector3:
	return Vector3.UP.rotated(Vector3.BACK,RAMP_ANGLE) if x < -1.05 and x > -13.1 else Vector3.UP

# Common terrain query API for the compact lesson and expanded course.
func surface_height(x:float,_z:float)->float:return surface_y(x)
func surface_gradient(x:float,_z:float)->Vector3:return surface_normal(x)
func outside(p:Vector3)->bool:return p.x< -18.0 or p.x>20.0 or absf(p.z)>11.5 or p.y< -3.0

func spawn_targets() -> void:
	clear_targets()
	var wood := material(Color("#9b7046"),0.02,0.83)
	var bands := material(Color("#614b37"),0.0,0.85)
	var paint := material(Color("#be6b41"),0.4,0.6)
	for stack in 3:
		for row in 3:
			for col in 3:
				# The first row directly intersects a straight launch; two more
				# stacks provide a cascading target and lateral aim opportunities.
				var p := Vector3(3.0+stack*2.4,0.31+row*0.63,(col-1)*0.63)
				var target := LabTarget.new()
				target.name = "Target_%d_%d_%d" % [stack,row,col]
				target.mass = 3.2 if row == 0 else 2.7
				target.physics_material_override = PhysicsMaterial.new()
				target.physics_material_override.friction = 0.65
				target.physics_material_override.bounce = 0.05
				target.position = p
				target.collision_layer = 2
				target.collision_mask = 7
				var shape := CollisionShape3D.new()
				var geometry := BoxShape3D.new()
				geometry.size = Vector3(0.60,0.60,0.60)
				shape.shape = geometry
				target.add_child(shape)
				target.add_child(decoration(geometry.size,Vector3.ZERO,wood))
				for side in [-1,1]:
					target.add_child(decoration(Vector3(0.025,0.56,0.11),Vector3(side*0.305,0,-0.20),bands))
					target.add_child(decoration(Vector3(0.025,0.56,0.11),Vector3(side*0.305,0,0.20),bands))
					target.add_child(decoration(Vector3(0.56,0.11,0.025),Vector3(0,0.18,side*0.305),paint))
				add_child(target)
				targets.append(target)

func clear_targets() -> void:
	for target in targets:
		if is_instance_valid(target):
			remove_child(target)
			target.queue_free()
	targets.clear()

func _setup_light() -> void:
	var world := WorldEnvironment.new()
	environment = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#243850")
	sky_mat.sky_horizon_color = Color("#b2a1a0")
	sky_mat.ground_horizon_color = Color("#6a6e78")
	sky_mat.ground_bottom_color = Color("#20272e")
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 0.75
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_density = 0.003
	environment.fog_light_color = Color("#526276")
	world.environment = environment
	var exposure := CameraAttributesPhysical.new()
	exposure.exposure_aperture = 4.0
	exposure.exposure_shutter_speed = 250.0
	exposure.exposure_sensitivity = 100.0
	world.camera_attributes = exposure
	add_child(world)
	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-24,-38,0)
	key_light.light_intensity_lux = 9000.0
	key_light.light_temperature = 3900.0
	key_light.light_angular_distance = 1.2
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 55.0
	add_child(key_light)
	WebProfile.apply_environment(world,Color("#b8c5dc"),.65)
	WebProfile.apply_sun(key_light,Color("#ffbc80"),1.35)
	probe = ReflectionProbe.new()
	probe.size = Vector3(34,12,22)
	probe.position = Vector3(1,3,0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	set_quality(true)

func set_quality(high: bool) -> void:
	if WebProfile.compatibility(): high=false
	environment.ssr_enabled = high
	environment.ssao_enabled = high
	environment.ssil_enabled = high
	environment.glow_enabled = high
	environment.volumetric_fog_enabled = high
	environment.volumetric_fog_density = 0.006
	environment.volumetric_fog_albedo = Color("#a0a9b5")
	probe.visible = high
	for lamp in fill_lights:
		lamp.shadow_enabled = high and lamp.position.z>0

static func material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func box(size: Vector3,p: Vector3,mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Static_%d" % get_child_count()
	body.position = p
	body.collision_layer = 1
	body.collision_mask = 7
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	body.add_child(shape)
	body.add_child(decoration(size,Vector3.ZERO,mat))
	add_child(body)
	return body

func place_decoration(size: Vector3,p: Vector3,mat: Material) -> void:
	add_child(decoration(size,p,mat))

static func decoration(size: Vector3,p: Vector3,mat: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = mat
	visual.position = p
	return visual
