extends SubViewportContainer
## One isolated showroom viewport, no gameplay cameras/physics. The catalog
## uses baked images instead of fifteen live viewports; only the inspected
## tire receives this actual true-scale 3D orbit.
## The catalog may normalize thumbnails; the hero never scales actual rubber.
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
# Default actual floor-relative human eye. No per-class camera position,
# FOV, zoom, distance or mesh normalization. Only pitch toward the real tire
# center. The explicitly labeled opt-in detail fit is a separate view.
const HUMAN_EYE=Vector3(0.,1.65,7.25)
const HUMAN_FOV=46.
# Optional, presentation-only inspection camera. Never changes the true-scale
# default or the selected mesh/material/fitment/physical tire.
const DETAIL_FLAG:="--garage-detail-review"
const DETAIL_NEGATIVE:="--no-garage-detail-review"
const DETAIL_MARGIN:=1.22
const DETAIL_START_YAW:=-24.0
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
var detail_mode:=false
var detail_yaw_deg:=DETAIL_START_YAW
var detail_center:=Vector3.ZERO
var detail_radius:=0.0

static func detail_available()->bool:
	var args:=OS.get_cmdline_user_args()
	if DETAIL_NEGATIVE in args:return false
	if DETAIL_FLAG in args:return true
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('garage-detail-review') === '1'"))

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
	# Detail fit follows the actual SubViewport dimensions after a container
	# resize. Off/negative retains exactly the original callback behavior.
	if detail_available():view.size_changed.connect(_frame_showroom)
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
	# Default resizing is not a zoom operation. Same vertical FOV, eye point
	# and perspective projection for every tire and screen size. Only an
	# explicitly selected detail fit uses its measured viewport aspect.
	if not is_instance_valid(camera):return
	camera.fov=HUMAN_FOV
	camera.position=HUMAN_EYE
	if detail_mode and detail_radius>0.0 and is_instance_valid(view):_frame_detail()
	elif not item_id.is_empty():camera.look_at(target_center)
	if single_frame and view and is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_ONCE
# User-requested camera only. Both native and Web use this same conservative
# sphere fit to the actual unscaled rubber and visible attachment geometry.
# No mesh scaling, tire/fitting changes, gameplay camera or save mutations.
func set_detail_mode(enabled:bool)->void:
	var requested:=enabled and detail_available()
	if detail_mode==requested:return
	detail_mode=requested
	if detail_mode:
		detail_yaw_deg=DETAIL_START_YAW
		_measure_detail_radius()
	_frame_showroom()

func turn_detail_camera(delta_deg:float)->void:
	if not detail_mode or not detail_available():return
	detail_yaw_deg=wrapf(detail_yaw_deg+delta_deg,-180.,180.)
	_frame_showroom() # immediate user-only camera move; Web redraws once

func _frame_detail()->void:
	# KEEP_HEIGHT uses a vertical FOV. Use the tighter actual horizontal/
	# vertical half angle so even a narrow showroom retains the real shape.
	var aspect:=maxf(float(view.size.x)/maxf(float(view.size.y),1.),.05)
	var vertical_half:=deg_to_rad(HUMAN_FOV*.5)
	var half_angle:=minf(vertical_half,atan(tan(vertical_half)*aspect))
	var distance:=maxf(detail_radius*DETAIL_MARGIN/maxf(sin(half_angle),.01),detail_radius+camera.near+.04)
	var yaw:=deg_to_rad(detail_yaw_deg)
	var direction:=Vector3(sin(yaw),.18,cos(yaw)).normalized()
	camera.position=detail_center+direction*distance
	camera.look_at(detail_center)

func _aabb_radius(box:AABB,transform:Transform3D,center:Vector3,radius:float)->float:
	var result:=radius
	for i in 8:result=maxf(result,(transform*box.get_endpoint(i)-center).length())
	return result

func _attachment_radius(node:Node3D,parent_transform:Transform3D,center:Vector3,radius:float)->float:
	var t:=parent_transform*node.transform
	var result:=radius
	if node is MeshInstance3D and node.mesh:
		result=_aabb_radius(node.mesh.get_aabb(),t,center,result)
	elif node is MultiMeshInstance3D and node.multimesh:
		# Exact existing CPU poses are recorded for this opt-in showroom only,
		# before GPU upload/readback or a first Web UPDATE_ONCE redraw.
		var metadata:Variant=node.get_meta("garage_visual_bounds") if node.has_meta("garage_visual_bounds") else null
		if metadata is AABB:
			result=_aabb_radius(metadata,t,center,result)
		else:
			# Compatibility with an older fitting visual without the metadata.
			var batch:MultiMesh=node.multimesh
			if batch.mesh and batch.transform_format==MultiMesh.TRANSFORM_3D:
				var count:=batch.instance_count if batch.visible_instance_count<0 else mini(batch.instance_count,batch.visible_instance_count)
				var box:=batch.mesh.get_aabb()
				for i in count:result=_aabb_radius(box,t*batch.get_instance_transform(i),center,result)
	for child in node.get_children():
		if child is Node3D:result=_attachment_radius(child,t,center,result)
	return result

func _measure_detail_radius()->void:
	detail_radius=0.0
	if not is_instance_valid(model) or not model.mesh:return
	# The showroom model rotates about its actual vertical axis. This
	# rotation-invariant centre/radius contains every pose without moving it.
	var center:=Vector3(0.,local_support.get_center().y,0.)
	detail_center=model.position+center
	for surface in model.mesh.get_surface_count():
		var arrays:=model.mesh.surface_get_arrays(surface)
		if arrays.size()<=Mesh.ARRAY_VERTEX:continue
		var raw:Variant=arrays[Mesh.ARRAY_VERTEX]
		if not raw is PackedVector3Array:continue
		var vertices:PackedVector3Array=raw
		for v in vertices:detail_radius=maxf(detail_radius,v.distance_to(center))
	if detail_radius<=0.0:detail_radius=_aabb_radius(local_support,Transform3D.IDENTITY,center,0.)
	if is_instance_valid(fitting_visual):
		detail_radius=_attachment_radius(fitting_visual,Transform3D.IDENTITY,center,detail_radius)

func _merge_bounds(node:Node3D,parent_transform:Transform3D,bounds:AABB)->AABB:
	var t:=parent_transform*node.transform
	if node is MeshInstance3D and node.mesh:
		var box:AABB=node.mesh.get_aabb()
		for k in 8:bounds=bounds.expand(t*box.get_endpoint(k))
	for child in node.get_children():
		if child is Node3D:bounds=_merge_bounds(child,t,bounds)
	return bounds
func _fit_floor_and_target()->void:
	var tire_box:=model.mesh.get_aabb();local_support=tire_box
	if is_instance_valid(fitting_visual):local_support=_merge_bounds(fitting_visual,Transform3D.IDENTITY,local_support)
	# Actual unscaled outer mesh (plus fitting when previewed) touches floor.
	model.position=Vector3(0.,FLOOR_Y-local_support.position.y,0.)
	target_center=Vector3(0.,model.position.y+tire_box.get_center().y,0.)
	if detail_mode:_measure_detail_radius()
	_frame_showroom()
func _visibility()->void:
	if view:view.render_target_update_mode=(SubViewport.UPDATE_ONCE if single_frame else SubViewport.UPDATE_WHEN_VISIBLE) if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	set_process(is_visible_in_tree() and not single_frame)
func display_tire(id:String,design:int=0,level:int=0)->void:
	if id==item_id and design==design_id and level==fitting_level:return
	var spec:=Art.lookup(id);var changed:=id!=item_id
	if changed:
		item_id=id;model.mesh=Art.build(spec,128 if single_frame else 192)
		model.scale=Vector3.ONE;angle=0.0
	if changed or design!=design_id:
		design_id=design;model.material_override=Runtime.livery_material(spec,design)
	if changed or level!=fitting_level:
		fitting_level=level
		if is_instance_valid(fitting_visual):model.remove_child(fitting_visual);fitting_visual.queue_free();fitting_visual=null
		if level>0:
			fitting_visual=Runtime.Fittings.build_visual(Runtime.Fittings.id_for_level(id,level),id,detail_available());model.add_child(fitting_visual)
	_fit_floor_and_target()
	_pose()
	if single_frame and view and is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_ONCE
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
