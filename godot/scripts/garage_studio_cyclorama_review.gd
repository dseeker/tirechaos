extends RefCounted
## Independent native-only Garage studio option. World-space setup is fixed for
## every class; no gameplay, card, camera transform or collider changes.
const POSITIVE:="--garage-studio-cyclorama-review"
const NEGATIVE:="--no-garage-studio-cyclorama-review"
const FLOOR_Y:=-.14 # below original pedestal floor; never a physical collider
const BACKDROP_COLOR:=Color("#19232e")
const PEDESTAL_COLOR:=Color("#202b35")
const RING_COLOR:=Color("#9f704d")
const SKY_RADIANCE_NITS:=420.0
const SKY_AMBIENT_ENERGY:=.42
const KEY_POS:=Vector3(-3.8,4.7,4.4)
const KEY_SIZE:=Vector2(2.8,4.0)
const KEY_LUMENS:=32000.0
const RIM_POS:=Vector3(3.6,4.2,-2.8)
const RIM_SIZE:=Vector2(2.0,4.0)
const RIM_LUMENS:=22000.0
const FILL_POS:=Vector3(2.2,5.7,3.8)
const FILL_SIZE:=Vector2(2.2,2.4)
const FILL_LUMENS:=8000.0
const AIM:=Vector3(0.,1.15,0.)
static func requested(args:PackedStringArray)->bool:
	return POSITIVE in args and NEGATIVE not in args
static func effective(args:PackedStringArray,renderer:String,web:bool,physical:bool,source_v2:bool)->bool:
	return requested(args) and renderer=="forward_plus" and not web and physical and source_v2
static func enabled(physical:bool,source_v2:bool)->bool:
	return effective(OS.get_cmdline_user_args(),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),physical,source_v2)
static func backdrop_mesh()->ArrayMesh:
	# One continuous floor -> quarter-circle sweep -> rear wall, 2 sides ×
	# 35 rows. Explicit mathematical normals remain continuous at the sweep.
	# Original 3D geometry, not an image mask, and never a collision body.
	var profile:Array[Vector3]=[Vector3(0,FLOOR_Y,11.),Vector3(0,FLOOR_Y,-4.)]
	var profile_normals:Array[Vector3]=[Vector3.UP,Vector3.UP]
	for i in range(1,33):
		var t:=PI*.5*float(i)/32.
		profile.append(Vector3(0,FLOOR_Y+3.*(1.-cos(t)),-4.-3.*sin(t)))
		profile_normals.append(Vector3(0.,cos(t),sin(t)))
	profile.append(Vector3(0.,9.,-7.));profile_normals.append(Vector3(0.,0.,1.))
	var verts:=PackedVector3Array();var norms:=PackedVector3Array();var indices:=PackedInt32Array()
	for i in profile.size():
		for x in [-9.0,9.0]:
			verts.append(profile[i]+Vector3(x,0.,0.));norms.append(profile_normals[i])
	for i in range(profile.size()-1):
		var k:=i*2;indices.append_array(PackedInt32Array([k,k+2,k+1,k+1,k+2,k+3]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
static func backdrop()->MeshInstance3D:
	var node:=MeshInstance3D.new();node.name="GarageStudioCyclorama";node.mesh=backdrop_mesh()
	var mat:=StandardMaterial3D.new();mat.albedo_color=BACKDROP_COLOR;mat.roughness=.92;mat.metallic=0.;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	node.material_override=mat;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
static func softbox(scene:Node3D,label:String,pos:Vector3,size:Vector2,lumens:float,color:Color,casts_shadow:bool)->AreaLight3D:
	var light:=AreaLight3D.new();light.name=label;light.position=pos;light.area_size=size
	light.area_range=16.;light.area_attenuation=2.;light.area_normalize_energy=true
	light.light_intensity_lumens=lumens;light.light_energy=1.;light.light_color=color;light.light_size=.24
	light.shadow_enabled=casts_shadow;light.shadow_bias=.02;light.shadow_normal_bias=.12;light.shadow_blur=1.0
	scene.add_child(light);light.look_at(AIM);return light
static func apply(view:SubViewport,scene:Node3D,env:Environment,world:WorldEnvironment,pedestal:MeshInstance3D,ring:MeshInstance3D,fov:float)->CameraAttributesPhysical:
	# Transparent child viewports disable physical depth-of-field. Use a dark
	# opaque physical set instead; keep lens and measured tire geometry exact.
	view.transparent_bg=false;view.positional_shadow_atlas_size=2048
	env.background_color=BACKDROP_COLOR;env.background_mode=Environment.BG_COLOR
	# Source HDR sky remains exact. Lower actual radiance/intensity and energy,
	# not the ineffective ambient color at 100% sky contribution.
	env.background_intensity=SKY_RADIANCE_NITS;env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;env.ambient_light_sky_contribution=1.;env.ambient_light_energy=SKY_AMBIENT_ENERGY
	# Keep original light nodes for source identity, but do not double-light.
	for child in scene.get_children():
		if child is Light3D:child.hide()
	scene.add_child(backdrop())
	softbox(scene,"GarageStudioWarmKey",KEY_POS,KEY_SIZE,KEY_LUMENS,Color("#fff0dd"),true)
	softbox(scene,"GarageStudioCoolRim",RIM_POS,RIM_SIZE,RIM_LUMENS,Color("#d2e3ff"),false)
	softbox(scene,"GarageStudioNeutralFill",FILL_POS,FILL_SIZE,FILL_LUMENS,Color("#f4f4ed"),false)
	var stage_material:=pedestal.material_override.duplicate() as StandardMaterial3D;stage_material.albedo_color=PEDESTAL_COLOR;stage_material.roughness=.78;pedestal.material_override=stage_material
	var trim_material:=ring.material_override.duplicate() as StandardMaterial3D;trim_material.albedo_color=RING_COLOR;ring.material_override=trim_material
	# Same physical aperture/shutter/ISO as original studio, and world (not
	# Camera3D) camera attributes. Focus follows measured target distance,
	# so opaque viewport does not blur the child close-up by stale 10m focus.
	var optics:=world.camera_attributes.duplicate() as CameraAttributesPhysical
	optics.frustum_focal_length=12./tan(deg_to_rad(fov*.5));world.camera_attributes=optics;return optics
