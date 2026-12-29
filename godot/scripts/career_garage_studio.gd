extends SubViewportContainer
signal detail_view_changed(enabled:bool)
## One isolated showroom viewport, no gameplay cameras/physics. The catalog
## uses baked images instead of fifteen live viewports; only the inspected
## tire receives this actual true-scale 3D orbit.
## The catalog may normalize thumbnails; the hero never scales actual rubber.
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
const DetailView=preload("res://scripts/garage_detail_view_review.gd")
const CycloramaReview=preload("res://scripts/garage_studio_cyclorama_review.gd")
const RubberSourceReview=preload("res://scripts/garage_studio_rubber_source_review.gd")
# Actual floor-relative human eye. No per-class camera position, FOV, zoom,
# distance or mesh normalization. Only pitch toward the real tire center.
const HUMAN_EYE=Vector3(0.,1.65,7.25)
const HUMAN_FOV=46.
const FLOOR_Y=0.
const METER_MARKER=Vector3(-2.32,0.,.10)
# Common matte floor and one fixed real studio area-like spot. The actual eye,
# FOV, original source HDR exposure and all per-class model sizes stay fixed.
const CONTACT_KEY_POSITION=Vector3(-2.,7.5,3.8)
const CONTACT_KEY_LUMENS=35000.
const FLOOR_COLOR=Color("#526069")
# WebGL has no physical exposure calibration; fixed renderer-specific slate
# reflectance matches the actual native tone without any per-tire variation.
const WEB_FLOOR_COLOR=Color("#3d4a54")
var detail_view_review:=false
var detail_view_active:=false
var detail_distance:=0.0
var detail_aspect:=1.0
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
var local_support:AABB
var target_center:=Vector3.ZERO
var primary_key:DirectionalLight3D
var contact_key:SpotLight3D
var cyclorama_review_active:=false
var rubber_source_review_active:=false
var cyclorama_optics:CameraAttributesPhysical
func _ready()->void:
	detail_view_review=DetailView.enabled()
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
			primary_key=light
			light.shadow_enabled=true
			light.directional_shadow_max_distance=12.0
			light.shadow_bias=.025 if physical else .12
			light.shadow_normal_bias=.25 if physical else .65
			light.shadow_blur=1.1
			light.shadow_contact_shadows_allow=true
		scene.add_child(light)
	# One real fixed geometry-shadowing fill above the actual floor. Never
	# reposition, resize or change intensity with tire class/selected design.
	contact_key=SpotLight3D.new()
	contact_key.position=CONTACT_KEY_POSITION
	contact_key.spot_range=14.
	contact_key.spot_angle=42.
	contact_key.light_color=Color("#f5f6ef")
	contact_key.light_energy=1. if physical else .38
	contact_key.light_intensity_lumens=CONTACT_KEY_LUMENS
	contact_key.light_size=.28
	contact_key.shadow_enabled=true
	contact_key.shadow_bias=.025 if physical else .12
	contact_key.shadow_normal_bias=.22 if physical else .60
	contact_key.shadow_blur=1.25
	contact_key.shadow_contact_shadows_allow=true
	scene.add_child(contact_key)
	contact_key.look_at(Vector3(0.,FLOOR_Y,0.))
	pedestal=MeshInstance3D.new()
	var disk:=CylinderMesh.new()
	disk.top_radius=2.60
	disk.bottom_radius=2.70
	disk.height=.115
	pedestal.mesh=disk
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=FLOOR_COLOR if physical else WEB_FLOOR_COLOR
	metal.metallic=.14
	metal.roughness=.70
	pedestal.material_override=metal
	# The stage is a shadow receiver, not an occluder. In compatibility
	# avoid its fine self-shadow acne while preserving tire-cast shadows.
	if not physical:pedestal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pedestal.position.y=FLOOR_Y-disk.height*.5
	scene.add_child(pedestal)
	ring=MeshInstance3D.new()
	var band:=TorusMesh.new()
	band.inner_radius=2.58
	band.outer_radius=2.63
	band.rings=96
	band.ring_segments=12
	ring.mesh=band
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("#b78051")
	ring.material_override=glow
	if not physical:ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y=FLOOR_Y+.003
	scene.add_child(ring)
	cyclorama_review_active=CycloramaReview.enabled(physical,observed_studio)
	if cyclorama_review_active:cyclorama_optics=CycloramaReview.apply(view,scene,env,world,pedestal,ring,HUMAN_FOV)
	_add_meter_marker(scene)
	model=MeshInstance3D.new()
	scene.add_child(model)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=HUMAN_FOV
	camera.near=.05
	camera.far=30.
	camera.position=HUMAN_EYE
	scene.add_child(camera)
	camera.look_at(Vector3(0.,FLOOR_Y+.2075,0.))
	camera.current=true
	resized.connect(_frame_showroom)
	if detail_view_review:view.size_changed.connect(_frame_showroom)
	visibility_changed.connect(_visibility)
	_frame_showroom()
	_visibility()
func _marker_box(scene:Node3D,center:Vector3,extent:Vector3,material:StandardMaterial3D)->void:
	var node:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=extent
	node.mesh=mesh;node.position=center;node.material_override=material;scene.add_child(node)
func _add_meter_marker(scene:Node3D)->void:
	# Fixed one-metre showroom reference, never scaled with the selected tire.
	var dark:=StandardMaterial3D.new();dark.albedo_color=Color("#465664");dark.metallic=.55;dark.roughness=.38
	var mark:=StandardMaterial3D.new();mark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mark.albedo_color=Color("#cbb794")
	_marker_box(scene,METER_MARKER+Vector3(0,.5,0),Vector3(.028,1.,.04),dark)
	_marker_box(scene,METER_MARKER+Vector3(0,.012,0),Vector3(.16,.024,.10),dark)
	for i in 5:
		var width:=.13 if i%2==0 else .075
		_marker_box(scene,METER_MARKER+Vector3(width*.37,i*.25,.023),Vector3(width,.015,.013),mark)
	var label:=Label3D.new();label.text="1 m";label.font_size=40;label.pixel_size=.0035;label.modulate=Color("#eadcc4");label.outline_size=4;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.position=METER_MARKER+Vector3(.12,1.10,.04);scene.add_child(label)
func _frame_showroom()->void:
	# Resizing the viewport is not a zoom operation. Same vertical FOV,
	# eye point and perspective projection for every tire and screen size.
	if not is_instance_valid(camera):return
	camera.fov=HUMAN_FOV
	camera.position=HUMAN_EYE
	if detail_view_active:
		# A narrower aspect than the explicit framing supports is a return
		# to honest True Scale, never a hidden automatic zoom.
		if float(view.size.x)/maxf(1.,float(view.size.y))<detail_aspect-.001:
			detail_view_active=false;detail_distance=0.0;detail_aspect=1.0;detail_view_changed.emit(false)
		else:camera.position=target_center+DetailView.DETAIL_DIRECTION.normalized()*detail_distance
	if not item_id.is_empty():
		camera.look_at(target_center)
		if is_instance_valid(cyclorama_optics):cyclorama_optics.frustum_focus_distance=maxf(.1,camera.position.distance_to(target_center))
	if single_frame and view and is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_ONCE
func _merge_bounds(node:Node3D,parent_transform:Transform3D,bounds:AABB)->AABB:
	var t:=parent_transform*node.transform
	if node is MeshInstance3D and node.mesh:
		var box:AABB=node.mesh.get_aabb()
		for k in 8:bounds=bounds.expand(t*box.get_endpoint(k))
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		# Exact authored preview instance poses and actual primitive vertices.
		# MultiMesh buffer readback is unavailable on the Dummy renderer; a
		# rotated primitive's AABB can also overestimate floor support.
		var poses:Array=node.get_meta("preview_instance_transforms",[])
		var mesh:Mesh=node.multimesh.mesh
		var vertices:=PackedVector3Array()
		for surface in mesh.get_surface_count():
			var arrays:=mesh.surface_get_arrays(surface)
			if arrays.size()>Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		for pose in poses:
			var instance_transform:Transform3D=t*pose
			for vertex in vertices:bounds=bounds.expand(instance_transform*vertex)
	for child in node.get_children():
		if child is Node3D:bounds=_merge_bounds(child,t,bounds)
	return bounds
func _fit_floor_and_target()->void:
	var tire_box:=model.mesh.get_aabb();local_support=tire_box
	if is_instance_valid(fitting_visual):local_support=_merge_bounds(fitting_visual,Transform3D.IDENTITY,local_support)
	# Actual unscaled outer mesh (plus fitting when previewed) touches floor.
	model.position=Vector3(0.,FLOOR_Y-local_support.position.y,0.)
	target_center=Vector3(0.,model.position.y+tire_box.get_center().y,0.)
	_frame_showroom()
func _visibility()->void:
	if not is_visible_in_tree() and detail_view_active:set_detail_view(false)
	if view:view.render_target_update_mode=(SubViewport.UPDATE_ONCE if single_frame else SubViewport.UPDATE_WHEN_VISIBLE) if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	set_process(is_visible_in_tree() and not single_frame)
func display_tire(id:String,design:int=0,level:int=0)->void:
	if id==item_id and design==design_id and level==fitting_level:return
	var spec:=Art.lookup(id);var changed:=id!=item_id
	if changed and detail_view_active:set_detail_view(false)
	if changed:
		item_id=id;model.mesh=Art.build(spec,128 if single_frame else 192)
		model.scale=Vector3.ONE;angle=0.0
	if changed or design!=design_id:
		design_id=design
		var base_material:=Runtime.livery_material(spec,design)
		var studio_material:=RubberSourceReview.apply(base_material)
		rubber_source_review_active=studio_material!=base_material
		model.material_override=studio_material
	if changed or level!=fitting_level:
		fitting_level=level
		if is_instance_valid(fitting_visual):model.remove_child(fitting_visual);fitting_visual.queue_free();fitting_visual=null
		if level>0:
			fitting_visual=Runtime.Fittings.build_visual(Runtime.Fittings.id_for_level(id,level),id,true);model.add_child(fitting_visual)
	_fit_floor_and_target()
	_pose()
	if single_frame and view and is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_ONCE
func set_detail_view(enabled:bool)->bool:
	var previous:=detail_view_active
	if enabled:
		if not detail_view_review or not is_instance_valid(model) or not model.mesh or not is_instance_valid(view):return false
		if detail_view_active:return true
		var box:=model.mesh.get_aabb()
		detail_aspect=minf(DetailView.DETAIL_MIN_ASPECT,float(view.size.x)/maxf(1.,float(view.size.y)))
		detail_distance=DetailView.camera_distance(box,detail_aspect,HUMAN_FOV,box.get_center())
		detail_view_active=true
	else:
		detail_view_active=false;detail_distance=0.0;detail_aspect=1.0
	_frame_showroom()
	if previous!=detail_view_active:detail_view_changed.emit(detail_view_active)
	return detail_view_active==enabled
func _pose()->void:
	model.rotation.y=deg_to_rad(27.0)+sin(angle)*.48
	model.rotation.x=0.0 # upright tire stays physically floor-supported
	model.rotation.z=0.0
func _process(delta:float)->void:
	if not auto_orbit:return
	var settings:=get_node_or_null("/root/PlayerSettings")
	if settings and bool(settings.values.get("reduce_motion",false)):return
	angle=fposmod(angle+delta*.47,TAU*10)
	_pose()
