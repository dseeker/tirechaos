class_name WebProfile
extends RefCounted
## Renderer-specific visual budget; never changes terrain, tire specs,
## collision shapes, scores, progression, replay or physical tick rate.
static func compatibility() -> bool:
	return OS.has_feature("web") or (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility")

## Separate dedicated Web profile, explicit staged argument only, no
## device sniffing, automatic downscale, renderer switch or physics changes.
static func ipad_full_quality_requested(web:bool,args:PackedStringArray)->bool:
	return web and "--ipad-full-quality-review" in args and "--no-ipad-full-quality-review" not in args

static func ipad_full_quality_active()->bool:
	return ipad_full_quality_requested(OS.has_feature("web"),OS.get_cmdline_user_args())

static func web_visual_low()->bool:
	return compatibility() and not ipad_full_quality_active()

static func apply_environment(world:WorldEnvironment,ambient:Color=Color("#e4e6ed"),energy:float=0.58) -> void:
	if not compatibility(): return
	var env:=world.environment
	if env==null: return
	# WebGL cannot render Forward+ effects. Retain the authored sky and sun
	# with non-photometric energy on the WEB platform, not underexposed lux.
	env.ssao_enabled=false
	env.ssil_enabled=false
	env.ssr_enabled=false
	env.sdfgi_enabled=false
	env.volumetric_fog_enabled=false
	env.glow_enabled=false
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=ambient
	env.ambient_light_energy=energy
	env.ambient_light_sky_contribution=0.15
	env.background_intensity=1.0
	env.background_energy_multiplier=0.82
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.05
	world.camera_attributes=null

static func apply_sun(light:DirectionalLight3D,color:Color=Color("#fff4d9"),energy:float=1.8) -> void:
	if not compatibility(): return
	light.light_color=color
	light.light_energy=energy
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance=minf(light.directional_shadow_max_distance,35.0)
	light.directional_shadow_fade_start=.72
	light.shadow_contact_shadows_allow=false
	WebStableGroundShadows.install(light)

static func apply_lamp(light:OmniLight3D,energy:float=1.15) -> void:
	if not compatibility(): return
	light.light_energy=energy
	light.shadow_enabled=false

# Web visual-only mesh variants use the source's importer-generated LODs.
# Full source meshes remain available for physics hulls and native rendering.
# Cache per source, not per instance: 50 boulders must not duplicate buffers.
static var visual_lods:Dictionary={}
static func visual_mesh(source:Mesh,triangle_target:int=1200)->Mesh:
	if not compatibility() or source==null or ipad_full_quality_active():return source
	return reduced_mesh(source,triangle_target)

static func reduced_mesh(source:Mesh,triangle_target:int=1200,use_cache:bool=true)->Mesh:
	if not source is ArrayMesh or source.get_blend_shape_count()>0:return source
	var key:String=str(source.get_instance_id())+":"+str(triangle_target)
	if use_cache and visual_lods.has(key):return visual_lods[key]
	var imported:=ImporterMesh.from_mesh(source)
	var result:=ArrayMesh.new()
	var any_reduction:=false
	for i in source.get_surface_count():
		var arrays:=source.surface_get_arrays(i)
		var original:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var selected:=original
		# Importer LODs are real, topology-preserving index sets. Never drop
		# arbitrary triangles or alter the original Wood/rock collision hull.
		if original.size()>triangle_target*3:
			for j in imported.get_surface_lod_count(i):
				var candidate:=imported.get_surface_lod_indices(i,j)
				if candidate.size()>=3 and candidate.size()<selected.size(): selected=candidate
				if selected.size()<=triangle_target*3:break
		if selected.size()!=original.size():any_reduction=true
		if not selected.is_empty():arrays[Mesh.ARRAY_INDEX]=selected
		var flags:int=source.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(source.surface_get_primitive_type(i),arrays,[],{},flags)
		result.surface_set_material(i,source.surface_get_material(i))
		result.surface_set_name(i,source.surface_get_name(i))
	var answer:Mesh=result if any_reduction else source
	if use_cache:visual_lods[key]=answer
	return answer

static func optimize_visual_tree(node:Node,triangle_target:int=1200,cast:bool=false)->void:
	if not compatibility():return
	for child in node.find_children("*","MeshInstance3D",true,false):
		var visual:MeshInstance3D=child
		if not ipad_full_quality_active():
			if visual.mesh!=null:visual.mesh=reduced_mesh(visual.mesh,triangle_target)
			visual.lod_bias=.5
		if not cast:visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
