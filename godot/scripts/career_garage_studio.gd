extends SubViewportContainer
## One isolated showroom viewport, no gameplay cameras/physics. The catalog
## uses baked images instead of fifteen live viewports; only the inspected
## tire receives this 3D orbit.
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
var view:SubViewport
var model:MeshInstance3D
var camera:Camera3D
var pedestal:MeshInstance3D
var ring:MeshInstance3D
var angle:=0.0
var item_id:=""
var design_id:=-1
var fitting_level:=-1
var fitting_visual:Node3D
var single_frame:=false
var auto_orbit:=true
func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	stretch=true
	custom_minimum_size=Vector2(330,350)
	single_frame=OS.has_feature("web")
	view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE if single_frame else SubViewport.UPDATE_WHEN_VISIBLE
	view.msaa_3d=Viewport.MSAA_DISABLED
	add_child(view)
	var scene:=Node3D.new()
	view.add_child(scene)
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#151e27")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#b9d1e6")
	env.ambient_light_energy=.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.environment=env
	var physical:bool=ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)
	if physical:
		var exposure:=CameraAttributesPhysical.new()
		exposure.exposure_aperture=8.0
		exposure.exposure_shutter_speed=250.0
		exposure.exposure_sensitivity=125.0
		world.camera_attributes=exposure
	var observed_studio:=SourceStudio.enabled()
	if observed_studio:SourceStudio.apply(env,world,physical)
	scene.add_child(world)
	var lights:=SourceStudio.lamps() if observed_studio else [[Vector3(-36,-44,0),Color("#f9f7f2"),3.1,52000.0],[Vector3(-22,138,0),Color("#8ec9ff"),4.4,65000.0],[Vector3(-54,70,0),Color("#fcfffa"),1.65,25000.0]]
	for lamp in lights:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=lamp[0]
		light.light_color=lamp[1]
		light.light_energy=1.0 if physical else lamp[2]
		light.light_intensity_lux=lamp[3]
		if lamp[0].y==-44:
			light.shadow_enabled=true
			light.directional_shadow_max_distance=12.0
		scene.add_child(light)
	pedestal=MeshInstance3D.new()
	var disk:=CylinderMesh.new()
	disk.top_radius=1.27
	disk.bottom_radius=1.37
	disk.height=.115
	pedestal.mesh=disk
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("#151d26")
	metal.metallic=.68
	metal.roughness=.46
	pedestal.material_override=metal
	pedestal.position.y=-1.05
	scene.add_child(pedestal)
	ring=MeshInstance3D.new()
	var band:=TorusMesh.new()
	band.inner_radius=1.27
	band.outer_radius=1.31
	band.rings=96
	band.ring_segments=12
	ring.mesh=band
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("#b78051")
	ring.material_override=glow
	ring.position.y=-1.002
	scene.add_child(ring)
	model=MeshInstance3D.new()
	scene.add_child(model)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.size=2.62
	camera.position=Vector3(0,.80,5.25)
	scene.add_child(camera)
	camera.look_at(Vector3(0,-.07,0))
	camera.current=true
	resized.connect(_frame_showroom)
	visibility_changed.connect(_visibility)
	_frame_showroom()
	_visibility()
func _frame_showroom()->void:
	# Product display only: the existing physical radius normalization is
	# retained; frame the full hollow carcass/pedestal on wide and narrow
	# viewports without ever changing the actual tire's physical scale.
	if not is_instance_valid(camera):return
	var aspect:=maxf(.35,size.x/maxf(1.,size.y))
	camera.size=maxf(2.62,2.88/aspect)
func _visibility()->void:
	if view:view.render_target_update_mode=(SubViewport.UPDATE_ONCE if single_frame else SubViewport.UPDATE_WHEN_VISIBLE) if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	set_process(is_visible_in_tree() and not single_frame)
func display_tire(id:String,design:int=0,level:int=0)->void:
	if id==item_id and design==design_id and level==fitting_level:return
	var spec:=Art.lookup(id);var changed:=id!=item_id
	if changed:
		item_id=id;model.mesh=Art.build(spec,128 if single_frame else 192)
		model.scale=Vector3.ONE/float(spec.radius);angle=0.0
	if changed or design!=design_id:
		design_id=design;model.material_override=Runtime.livery_material(spec,design)
	if changed or level!=fitting_level:
		fitting_level=level
		if is_instance_valid(fitting_visual):model.remove_child(fitting_visual);fitting_visual.queue_free();fitting_visual=null
		if level>0:
			fitting_visual=Runtime.Fittings.build_visual(Runtime.Fittings.id_for_level(id,level),id);model.add_child(fitting_visual)
	_pose()
	if single_frame and view and is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_ONCE
func _pose()->void:
	model.rotation.y=deg_to_rad(27.0)+sin(angle)*.48
	model.rotation.x=deg_to_rad(-6.0)+sin(angle*.6)*.035
func _process(delta:float)->void:
	if not auto_orbit:return
	var settings:=get_node_or_null("/root/PlayerSettings")
	if settings and bool(settings.values.get("reduce_motion",false)):return
	angle=fposmod(angle+delta*.47,TAU*10)
	_pose()
