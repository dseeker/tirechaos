extends Node3D
## Standalone terrain/physics vertical slice. No campaign or current-release
## state is modified. Prototype launch: W/S power, A/D heading, Space, R reset.
var world:EverestTerrain
var tire:TireDeformableBody
var camera:Camera3D
var lens_fx:CinematicLensFX
var rubber:ShaderMaterial
var ui:Label
var heading_deg:=90.0
var launch_speed:=20.0
var state:="READY"
var elapsed:=0.0
var path_length:=0.0
var top_speed:=0.0
var lowest_altitude:=9999.0
var largest_airtime:=0.0
var launch_position:=Vector3.ZERO
var contact_count:=0
var last_position:=Vector3.ZERO
var run_rest:=preload("res://scripts/run_rest_detector.gd").new()
var valley_seen:=false
var airborne_time:=0.0
var headless:=false

func _ready()->void:
	headless=DisplayServer.get_name()=="headless"
	world=EverestTerrain.new()
	world.name="EverestTrueScale"
	add_child(world)
	world.build()
	if not headless:
		_lighting()
		camera=Camera3D.new()
		camera.far=16000.0
		camera.near=0.1
		camera.fov=65.0
		add_child(camera)
		camera.make_current()
		lens_fx=CinematicLensFX.create_for_scene(self)
		var layer:=CanvasLayer.new()
		add_child(layer)
		ui=Label.new()
		ui.position=Vector2(24,18)
		ui.add_theme_font_size_override("font_size",20)
		ui.add_theme_color_override("font_outline_color",Color.BLACK)
		ui.add_theme_constant_override("outline_size",8)
		layer.add_child(ui)
	reset()
func _lighting()->void:
	var environment:=Environment.new()
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	sky.sky_material=pano
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky=sky
	environment.background_mode=Environment.BG_SKY
	environment.background_intensity=15000.0
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	environment.fog_enabled=true
	environment.fog_light_color=Color("#a6c8ed")
	environment.fog_density=0.00006
	var env:=WorldEnvironment.new()
	env.environment=environment
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=400.0
	exposure.exposure_sensitivity=125.0
	env.camera_attributes=exposure
	add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.basis=Basis.looking_at(-Vector3(-0.43,0.68,0.59).normalized(),Vector3.UP)
	sun.light_intensity_lux=95000.0
	sun.light_temperature=6500.0
	sun.light_angular_distance=0.53
	sun.shadow_enabled=true
	sun.shadow_normal_bias=0.45
	sun.directional_shadow_max_distance=420.0
	add_child(sun)
func reset()->void:
	if is_instance_valid(tire):
		tire.collision_layer=0
		tire.queue_free()
	# Existing tire body/deformation instrumentation, no artificial drive.
	tire=TireDeformableBody.new()
	tire.name="PrototypeMonsterTire"
	tire.mass=50.0
	tire.deformation.configure(TireSpec.SPECS[TireSpec.Type.MONSTER],TireSpec.Type.MONSTER)
	tire.freeze=true
	tire.continuous_cd=true
	tire.contact_monitor=true
	tire.max_contacts_reported=16
	tire.collision_layer=4
	tire.collision_mask=1
	tire.linear_damp=0.025
	tire.angular_damp=0.025
	var mat:=PhysicsMaterial.new()
	mat.friction=0.72
	mat.bounce=0.20
	tire.physics_material_override=mat
	var c:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.radius=0.8
	cylinder.height=0.5
	c.shape=cylinder
	c.rotation.x=PI/2
	tire.add_child(c)
	if not headless:
		var m:=MeshInstance3D.new()
		m.mesh=TireMesh.build_hero_carcass(0.8,0.5,1.5)
		rubber=ShaderMaterial.new()
		rubber.shader=preload("res://shaders/rubber.gdshader")
		rubber.set_shader_parameter("radius",0.8)
		rubber.set_shader_parameter("width",0.5)
		rubber.set_shader_parameter("tread",1.5)
		rubber.set_shader_parameter("carcass",true)
		m.material_override=rubber
		tire.add_child(m)
	launch_position=world.summit_position()+Vector3.UP*1.1
	tire.position=launch_position
	add_child(tire)
	tire.body_entered.connect(func(body):
		if body.is_in_group(EverestTerrain.COLLISION_GROUP):contact_count+=1)
	world.request_chunks(launch_position)
	state="READY"
	elapsed=0.0
	path_length=0.0
	top_speed=0.0
	lowest_altitude=launch_position.y+5000.0
	largest_airtime=0.0
	airborne_time=0.0
	contact_count=0
	run_rest.reset()
	valley_seen=false
	last_position=tire.position
func launch(speed:float,heading:float)->void:
	if state!="READY":return
	launch_speed=clampf(speed,2.0,30.0)
	heading_deg=fposmod(heading,360.0)
	var a:=deg_to_rad(heading_deg)
	var dir:=Vector3(sin(a),0,-cos(a))
	tire.rotation.y=atan2(-dir.z,dir.x)
	tire.freeze=false
	tire.linear_velocity=dir*launch_speed
	tire.angular_velocity=Vector3.UP.cross(dir)*(launch_speed/0.8)
	state="RUNNING"
func _physics_process(delta:float)->void:
	if state!="RUNNING":return
	var p:=tire.position
	var v:=tire.linear_velocity
	if not p.is_finite() or not v.is_finite() or not tire.angular_velocity.is_finite():
		finish("UNSTABLE");return
	if world.outside_map(p):
		finish("OFF MAP");return
	world.request_chunks(p,v)
	if not headless and rubber!=null:tire.deformation.apply(rubber)
	elapsed+=delta
	path_length+=last_position.distance_to(p)
	last_position=p
	top_speed=maxf(top_speed,v.length())
	lowest_altitude=minf(lowest_altitude,p.y+5000.0)
	if p.y-world.height(p.x,p.z)>2.0:
		airborne_time+=delta
		largest_airtime=maxf(largest_airtime,airborne_time)
	else:airborne_time=0.0
	if not valley_seen and world.reached_valley(p):valley_seen=true
	if run_rest.observe(tire,0.8,delta):finish("RESTED")
func finish(result:String)->void:
	state=result
	tire.freeze=true
func _unhandled_input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed:return
	match event.keycode:
		KEY_A:heading_deg=fposmod(heading_deg-5,360.0)
		KEY_D:heading_deg=fposmod(heading_deg+5,360.0)
		KEY_W:launch_speed=minf(30.0,launch_speed+1)
		KEY_S:launch_speed=maxf(2.0,launch_speed-1)
		KEY_SPACE:launch(launch_speed,heading_deg)
		KEY_R:reset()
		KEY_L:
			if is_instance_valid(lens_fx):lens_fx.toggle_scene()
func _process(delta:float)->void:
	if headless:return
	var p:=tire.position
	var a:=deg_to_rad(heading_deg)
	var direction:=Vector3(sin(a),0,-cos(a)) if state=="READY" else tire.linear_velocity.slide(Vector3.UP).normalized()
	if direction.length()<0.5:direction=Vector3(sin(a),0,-cos(a))
	var cp:=p-direction*18.0+Vector3.UP*9.0
	cp.y=maxf(cp.y,world.height(cp.x,cp.z)+5.0)
	if camera.position.length_squared()<1.0 or state=="READY":camera.position=cp
	else:camera.position=camera.position.lerp(cp,1.0-exp(-delta*5.0))
	camera.look_at(p+direction*28.0+Vector3.UP*1.0)
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(delta,"PROTOTYPE_WIDE" if state=="RUNNING" else "LAUNCH_WIDE",camera,self,world)
	ui.text="EVEREST | TRUE SCALE TERRAIN PROTOTYPE\n%s  |  %.0f°  %.1f m/s\nAltitude %.0f m  •  Drop %.0f m  •  Path %.0f m\nSpeed %.1f km/h  •  %d physical chunks  •  A/D aim W/S power SPACE launch R reset"%[state,heading_deg,launch_speed,p.y+5000.0,maxf(0.0,launch_position.y-p.y),path_length,tire.linear_velocity.length()*3.6,world.fine.size()]
